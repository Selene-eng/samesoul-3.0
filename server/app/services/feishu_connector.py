"""单机个人账号的飞书 OAuth 与日历只读工具；凭据不下发、不进入聊天。"""
import base64
import hashlib
import json
import logging
import os
from pathlib import Path
import secrets
import threading
import time
from urllib.parse import urlencode, urlparse

from cryptography.fernet import Fernet, InvalidToken
from dotenv import dotenv_values
import httpx
from jsonschema import validate, ValidationError

from app.core.config import settings

SCOPES = ('calendar:calendar:read', 'calendar:calendar.event:read', 'offline_access')
API_ROOT = 'https://open.feishu.cn/open-apis'
AUTHORIZE_URL = 'https://accounts.feishu.cn/open-apis/authen/v1/authorize'


class FeishuError(Exception):
    """只传递已消敏的错误给用户。"""


class OAuthCallbackLogFilter(logging.Filter):
    def filter(self, record):
        if isinstance(record.args, tuple) and len(record.args) == 5:
            args = list(record.args)
            if '/connectors/cld_lark/callback' in str(args[2]):
                args[2] = str(args[2]).split('?', 1)[0]
                record.args = tuple(args)
        return True


def _client():
    return httpx.Client(trust_env=False, timeout=20, follow_redirects=False)


def credentials():
    path = Path(__file__).resolve().parents[2] / '.env.feishu.local'
    local = dotenv_values(path, interpolate=False) if path.is_file() else {}
    return tuple((os.getenv(key) or local.get(key) or fallback).strip() for key, fallback in (
        ('FEISHU_APP_ID', settings.feishu_app_id),
        ('FEISHU_APP_SECRET', settings.feishu_app_secret),
        ('FEISHU_REDIRECT_URI', settings.feishu_redirect_uri),
    ))


class FeishuConnector:
    def __init__(self):
        self._states = {}
        self._lock = threading.RLock()
        self.last_error = None

    def _read(self):
        root = Path(settings.feishu_private_dir)
        try:
            key = (root / 'key').read_bytes()
            data = json.loads(Fernet(key).decrypt((root / 'feishu.enc').read_bytes()))
            return data if isinstance(data, dict) else {}
        except (FileNotFoundError, InvalidToken, ValueError):
            return {}

    def _save(self, data):
        root = Path(settings.feishu_private_dir)
        root.mkdir(mode=0o700, parents=True, exist_ok=True)
        root.chmod(0o700)
        key_path = root / 'key'
        if not key_path.exists():
            with key_path.open('xb') as handle:
                os.fchmod(handle.fileno(), 0o600)
                handle.write(Fernet.generate_key())
        temp = root / (secrets.token_hex(8) + '.tmp')
        try:
            with temp.open('xb') as handle:
                os.fchmod(handle.fileno(), 0o600)
                handle.write(Fernet(key_path.read_bytes()).encrypt(json.dumps(data).encode()))
            temp.replace(root / 'feishu.enc')
        finally:
            temp.unlink(missing_ok=True)

    @staticmethod
    def _binding():
        app_id, secret, redirect = credentials()
        return hashlib.sha256((app_id + '\0' + secret + '\0' + redirect).encode()).hexdigest()

    def _tokens(self):
        data = self._read()
        return data if data.get('binding') == self._binding() else {}

    def status(self):
        app_id, secret, redirect = credentials()
        configured = bool(app_id and secret and redirect)
        data = self._tokens() if configured else {}
        authorized = bool(data.get('access_token'))
        usable = data.get('expires_at', 0) > time.time() or (
            bool(data.get('refresh_token')) and data.get('refresh_expires_at', 0) > time.time())
        connected = bool(configured and authorized and usable and data.get('verified_at') and not self.last_error)
        return {'id': 'cld_lark', 'name': '飞书', 'configured': configured,
                'authorized': authorized, 'connected': connected,
                'status': 'connected' if connected else ('authorization_required' if configured else 'setup_required'),
                'verified_at': data.get('verified_at'), 'error': self.last_error,
                'auth_method': 'oauth2_user', 'scopes': list(SCOPES),
                'authorization_path': '/v1/connectors/cld_lark/authorize' if configured else None,
                'message': '已通过本人 OAuth 授权并验证日历读取' if connected else (
                    self.last_error or ('需要打开飞书授权页并由本人确认' if configured else '请先在本机配置飞书 App ID 和 App Secret'))}

    def begin(self):
        app_id, secret, redirect = credentials()
        parsed = urlparse(redirect)
        if not app_id or not secret:
            raise FeishuError('请先在本机 .env.feishu.local 填写 App ID 和 App Secret')
        if parsed.scheme != 'http' or parsed.hostname != '127.0.0.1' or parsed.path != '/v1/connectors/cld_lark/callback':
            raise FeishuError('当前个人授权入口仅支持本机 127.0.0.1 回调')
        state, cookie, verifier = (secrets.token_urlsafe(32) for _ in range(3))
        with self._lock:
            self._states = {k: v for k, v in self._states.items() if v['expires'] > time.time()}
            self._states[state] = {'cookie_hash': hashlib.sha256(cookie.encode()).digest(),
                                   'verifier': verifier, 'expires': time.time() + 600,
                                   'binding': self._binding(), 'redirect': redirect}
        challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b'=').decode()
        query = {'client_id': app_id, 'redirect_uri': redirect, 'response_type': 'code',
                 'scope': ' '.join(SCOPES), 'state': state, 'prompt': 'consent',
                 'code_challenge': challenge, 'code_challenge_method': 'S256'}
        return AUTHORIZE_URL + '?' + urlencode(query), cookie

    def _post_token(self, body):
        try:
            with _client() as client:
                response = client.post(API_ROOT + '/authen/v2/oauth/token', json=body)
                response.raise_for_status()
                data = response.json()
            if not isinstance(data, dict) or str(data.get('code', 0)) != '0' or not data.get('access_token'):
                raise ValueError('unsuccessful')
            lifetime = int(data['expires_in'])
            if lifetime <= 0:
                raise ValueError('invalid lifetime')
            return data
        except (httpx.HTTPError, ValueError, TypeError, KeyError):
            raise FeishuError('飞书令牌交换失败，请检查应用密钥、回调地址、发布状态，重新授权') from None

    def _store_token(self, received, previous=None):
        old = previous or {}
        refresh = received.get('refresh_token') or old.get('refresh_token')
        refresh_expiry = (time.time() + int(received['refresh_token_expires_in'])) if received.get('refresh_token_expires_in') else old.get('refresh_expires_at', 0)
        data = {**old, 'binding': self._binding(), 'access_token': received['access_token'],
                'expires_at': time.time() + int(received['expires_in']),
                'refresh_token': refresh, 'refresh_expires_at': refresh_expiry,
                'scope': received.get('scope', old.get('scope', ''))}
        self._save(data)
        return data

    def callback(self, state, cookie, code=None, error=None):
        with self._lock:
            entry = self._states.pop(state, None)
            if not entry or entry['expires'] <= time.time() or not cookie or not secrets.compare_digest(
                entry['cookie_hash'], hashlib.sha256(cookie.encode()).digest()
            ) or entry['binding'] != self._binding():
                raise FeishuError('授权会话已失效或浏览器不匹配，请从本机重新开始授权')
            if error or not code:
                raise FeishuError('未完成飞书账号授权，请重新开始并由本人确认')
            app_id, secret, _ = credentials()
            received = self._post_token({'grant_type': 'authorization_code', 'client_id': app_id,
                                        'client_secret': secret, 'code': code, 'redirect_uri': entry['redirect'],
                                        'code_verifier': entry['verifier']})
            self._store_token(received)
            self.last_error = None
        return self.verify()

    def _access_token(self):
        with self._lock:
            data = self._tokens()
            if not data:
                raise FeishuError('请先完成飞书本人账号授权')
            if data.get('expires_at', 0) > time.time() + 60:
                return data['access_token']
            if not data.get('refresh_token') or data.get('refresh_expires_at', 0) <= time.time():
                raise FeishuError('飞书授权已过期，请重新登录授权')
            app_id, secret, _ = credentials()
            received = self._post_token({'grant_type': 'refresh_token', 'client_id': app_id,
                                        'client_secret': secret, 'refresh_token': data['refresh_token']})
            return self._store_token(received, data)['access_token']

    def _get(self, path, params):
        token = self._access_token()
        try:
            with _client() as client:
                response = client.get(API_ROOT + path, headers={'Authorization': 'Bearer ' + token}, params=params)
                response.raise_for_status()
                result = response.json()
            if not isinstance(result, dict) or str(result.get('code')) != '0' or not isinstance(result.get('data'), dict):
                raise ValueError('unsuccessful')
            return result['data']
        except (httpx.HTTPError, ValueError, TypeError):
            raise FeishuError('飞书日历读取失败，请检查用户权限、应用发布状态或重新授权') from None

    def verify(self):
        if not self.status()['configured']:
            return self.status()
        try:
            data = self._get('/calendar/v4/calendars', {'page_size': 50})
            if not isinstance(data.get('calendar_list'), list):
                raise FeishuError('飞书返回的日历数据格式异常，尚未确认连接成功')
            with self._lock:
                tokens = self._tokens()
                tokens['verified_at'] = time.time()
                self._save(tokens)
            self.last_error = None
        except FeishuError as error:
            self.last_error = str(error)
        return self.status()

    def tools(self):
        if not self.status()['connected']:
            return []
        return [{'type': 'function', 'function': {'name': name, 'description': description, 'parameters': schema}}
                for name, description, schema in TOOL_SCHEMAS]

    def call(self, name, args):
        schema = next((s for n, _, s in TOOL_SCHEMAS if n == name), None)
        if schema is None:
            return {'isError': True, 'error': '未开放此飞书工具'}
        try:
            validate(args, schema)
            if name == 'feishu_list_calendars':
                data = self._get('/calendar/v4/calendars', {'page_size': 50})
                return {'isError': False, 'calendars': [{k: c.get(k) for k in ('calendar_id', 'summary', 'role', 'type')}
                                                       for c in data.get('calendar_list', [])]}
            calendar_id = args['calendar_id']
            # 防止模型参数修改固定的 API 路径。
            data = self._get('/calendar/v4/calendars/' + calendar_id + '/events',
                             {k: str(v) for k, v in args.items() if k != 'calendar_id'})
            return {'isError': False, 'events': [{k: e.get(k) for k in ('event_id', 'summary', 'description', 'start_time', 'end_time', 'status')}
                                               for e in data.get('items', [])],
                    'has_more': data.get('has_more', False), 'page_token': data.get('page_token')}
        except ValidationError:
            return {'isError': True, 'error': '飞书查询参数格式错误，calendar_id 必须来自日历列表'}
        except FeishuError as error:
            self.last_error = str(error)
            return {'isError': True, 'error': self.last_error}


TOOL_SCHEMAS = [
    ('feishu_list_calendars', '读取本人授权的飞书日历列表，用于获取 calendar_id；只读。',
     {'type': 'object', 'properties': {}, 'additionalProperties': False}),
    ('feishu_list_events', '读取已授权飞书日历中的日程；先查询日历列表取得 calendar_id。结果为用户私有数据，不得再转发其他工具。',
     {'type': 'object', 'additionalProperties': False, 'required': ['calendar_id'], 'properties': {
         'calendar_id': {'type': 'string', 'pattern': r'^[A-Za-z0-9_.@-]+$', 'maxLength': 200},
         'start_time': {'type': 'string', 'pattern': r'^\d{10,13}$'},
         'end_time': {'type': 'string', 'pattern': r'^\d{10,13}$'},
         'page_size': {'type': 'integer', 'minimum': 1, 'maximum': 100},
         'page_token': {'type': 'string', 'maxLength': 2000}}}),
]
feishu_connector = FeishuConnector()
