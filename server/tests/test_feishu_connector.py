import json
import logging
from urllib.parse import urlparse, parse_qs

import httpx
import pytest
from fastapi.testclient import TestClient

from app.core.config import settings
from app.services import feishu_connector as module
from app.services.feishu_connector import FeishuConnector, FeishuError, OAuthCallbackLogFilter


@pytest.fixture
def connector(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, 'feishu_private_dir', str(tmp_path / 'private'))
    monkeypatch.setattr(module, 'credentials', lambda: ('cli_test', 'secret-test-value', 'http://127.0.0.1:8000/v1/connectors/cld_lark/callback'))
    instance = FeishuConnector()
    seen = []
    def handle(request):
        seen.append(request)
        if request.url.path.endswith('/oauth/token'):
            return httpx.Response(200, json={'code': 0, 'access_token': 'private-user-token', 'expires_in': 7200,
                                             'refresh_token': 'private-refresh-token', 'refresh_token_expires_in': 604800,
                                             'scope': ' '.join(module.SCOPES)})
        return httpx.Response(200, json={'code': 0, 'data': {'calendar_list': [{'calendar_id': 'cal.test', 'summary': '个人日历'}]}})
    monkeypatch.setattr(module, '_client', lambda: httpx.Client(transport=httpx.MockTransport(handle)))
    return instance, seen


def state_of(url):
    return parse_qs(urlparse(url).query)['state'][0]


def test_credential_configuration_never_means_user_authorization(connector):
    instance, seen = connector
    assert instance.status()['configured']
    assert not instance.status()['connected']
    assert not instance.status()['authorized']
    assert not instance.verify()['connected']
    assert not seen


@pytest.mark.parametrize('scenario', ['wrong-cookie', 'missing-cookie', 'expired', 'denied'])
def test_callback_must_match_browser_and_unexpired_state(connector, scenario):
    instance, seen = connector
    url, cookie = instance.begin()
    state = state_of(url)
    if scenario == 'expired':
        instance._states[state]['expires'] = 0
    with pytest.raises(FeishuError):
        instance.callback(state, 'wrong' if scenario == 'wrong-cookie' else None if scenario == 'missing-cookie' else cookie,
                          code=None if scenario == 'denied' else 'code', error='access_denied' if scenario == 'denied' else None)
    assert not seen
    assert not instance.status()['connected']


def test_oauth_pkce_storage_and_replay_protection(connector, tmp_path):
    instance, seen = connector
    url, cookie = instance.begin()
    query = parse_qs(urlparse(url).query)
    assert query['code_challenge_method'] == ['S256']
    assert 'client_secret' not in url
    status = instance.callback(state_of(url), cookie, code='authorization-code')
    assert status['connected']
    token_request = json.loads(seen[0].content)
    assert token_request['grant_type'] == 'authorization_code'
    assert token_request['code_verifier']
    assert seen[1].headers['authorization'] == 'Bearer private-user-token'
    root = tmp_path / 'private'
    assert b'private-user-token' not in (root / 'feishu.enc').read_bytes()
    assert b'private-refresh-token' not in (root / 'feishu.enc').read_bytes()
    assert (root / 'key').stat().st_mode & 0o777 == 0o600
    assert 'private-user-token' not in json.dumps(status)
    with pytest.raises(FeishuError):
        instance.callback(state_of(url), cookie, code='authorization-code')


def test_token_success_is_not_calendar_business_success(connector, monkeypatch):
    instance, seen = connector
    url, cookie = instance.begin()
    def handle(request):
        if request.method == 'POST':
            return httpx.Response(200, json={'code': 0, 'access_token': 'token', 'expires_in': 7200})
        return httpx.Response(200, json={'code': 99991672, 'msg': 'no calendar scope'})
    monkeypatch.setattr(module, '_client', lambda: httpx.Client(transport=httpx.MockTransport(handle)))
    status = instance.callback(state_of(url), cookie, 'code')
    assert status['authorized']
    assert not status['connected']
    assert 'token' not in json.dumps(status)


def test_refresh_rotation_is_persisted_and_secrets_are_not_returned(connector):
    instance, seen = connector
    instance._store_token({'access_token': 'expired', 'expires_in': -1, 'refresh_token': 'old-refresh', 'refresh_token_expires_in': 1000})
    assert instance.verify()['connected']
    body = json.loads(seen[0].content)
    assert body['grant_type'] == 'refresh_token' and body['refresh_token'] == 'old-refresh'
    assert instance._tokens()['refresh_token'] == 'private-refresh-token'


def test_invalid_calendar_id_cannot_change_remote_path(connector):
    instance, seen = connector
    result = instance.call('feishu_list_events', {'calendar_id': '../../authen/token'})
    assert result['isError'] and not seen
    assert instance.call('feishu_delete_event', {})['isError']


def test_local_callback_routes_do_not_return_secret_or_accept_replay(connector, monkeypatch):
    from app.main import app
    from app.api import feishu_routes
    instance, seen = connector
    monkeypatch.setattr(feishu_routes, 'feishu_connector', instance)
    with TestClient(app) as client:
        start = client.get('/v1/connectors/cld_lark/authorize', follow_redirects=False)
        assert start.status_code == 302
        assert 'HttpOnly' in start.headers['set-cookie'] and 'SameSite=lax' in start.headers['set-cookie']
        state = state_of(start.headers['location'])
        result = client.get('/v1/connectors/cld_lark/callback', params={'state': state, 'code': 'private-code'})
        assert result.status_code == 200
        assert '飞书已连接' in result.text
        assert 'private-user-token' not in result.text and 'private-code' not in result.text
        assert result.headers['referrer-policy'] == 'no-referrer'
        assert client.get('/v1/connectors/cld_lark/callback', params={'state': state, 'code': 'private-code'}).status_code == 400


def test_callback_access_logs_strip_authorization_code():
    record = logging.LogRecord('uvicorn.access', logging.INFO, '', 1, '%s %s %s %s %s',
        ('local', 'GET', '/v1/connectors/cld_lark/callback?code=secret&state=secret', '1.1', 200), None)
    OAuthCallbackLogFilter().filter(record)
    assert 'secret' not in record.getMessage()


def test_private_connector_rejects_untrusted_web_origin(monkeypatch):
    from app import main
    monkeypatch.setattr(main, 'credentials', lambda: ('app', 'configured-secret', 'local'))
    with TestClient(main.app) as client:
        assert client.get('/v1/bootstrap', headers={'Origin': 'https://untrusted.example'}).status_code == 403
