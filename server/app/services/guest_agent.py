import hashlib
import json
import os
import secrets
import sqlite3
import time
from contextlib import closing, contextmanager
from pathlib import Path
from urllib.parse import urlsplit

import httpx
from fastapi import HTTPException


GUEST_PROMPT = '你是访客小同，可以回答一般问题。你没有权限访问主人的记忆、安排、文件或工具；如果问到这些，说明你无法查看，不确认它们是否存在。'
TEMPORARY_PROMPT = '你是小同的临时聊天助手。只根据本次对话或一般知识回答。你没有历史记忆和外部工具，也不会保存长期记忆。'


def _digest(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def _db_path() -> Path:
    return Path(os.environ.get('PERSONAL_GUEST_DB', str(Path(__file__).resolve().parents[2] / 'guest_sessions.sqlite3')))


def _unavailable() -> HTTPException:
    return HTTPException(404, '邀请或会话不存在、已到期或已撤回。')


@contextmanager
def _transaction():
    path = _db_path()
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    os.close(os.open(path, os.O_CREAT | os.O_NOFOLLOW | os.O_WRONLY, 0o600))
    with closing(sqlite3.connect(path, timeout=5)) as db, db:
        db.row_factory = sqlite3.Row
        db.execute('PRAGMA foreign_keys = ON')
        db.execute('PRAGMA secure_delete = ON')
        db.executescript('''
            CREATE TABLE IF NOT EXISTS guest_invites (
                id TEXT PRIMARY KEY, secret_hash TEXT UNIQUE NOT NULL,
                expires_at INTEGER NOT NULL, created_at INTEGER NOT NULL,
                sessions_created INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE IF NOT EXISTS guest_sessions (
                secret_hash TEXT PRIMARY KEY, invite_id TEXT NOT NULL,
                expires_at INTEGER NOT NULL, messages TEXT NOT NULL DEFAULT '[]',
                turn_count INTEGER NOT NULL DEFAULT 0,
                in_flight TEXT, lease_until INTEGER NOT NULL DEFAULT 0,
                FOREIGN KEY (invite_id) REFERENCES guest_invites(id) ON DELETE CASCADE
            );
        ''')
        db.execute('BEGIN IMMEDIATE')
        yield db


def _purge(db, now: int):
    db.execute('DELETE FROM guest_invites WHERE expires_at <= ?', (now,))
    db.execute('DELETE FROM guest_sessions WHERE expires_at <= ?', (now,))


def purge_expired():
    with _transaction() as db:
        _purge(db, int(time.time()))


def create_invite(hours: int) -> dict:
    public_url = os.environ.get('PERSONAL_GUEST_PUBLIC_URL', '').strip().rstrip('/')
    parsed = urlsplit(public_url)
    if (
        not parsed.hostname or parsed.username is not None or parsed.query or parsed.fragment or parsed.path
        or (parsed.scheme != 'https' and not (parsed.scheme == 'http' and parsed.hostname in {'localhost', '127.0.0.1', '::1'}))
    ):
        raise HTTPException(503, '尚未配置独立访客站点。')
    if not os.environ.get('PERSONAL_GUEST_MODEL_URL') or not os.environ.get('PERSONAL_GUEST_MODEL'):
        raise HTTPException(503, '尚未配置隔离聊天模型。')
    now = int(time.time())
    invite_id, token = secrets.token_hex(16), secrets.token_urlsafe(32)
    expires = now + hours * 3600
    with _transaction() as db:
        _purge(db, now)
        if db.execute('SELECT COUNT(*) FROM guest_invites').fetchone()[0] >= 20:
            raise HTTPException(429, '有效邀请过多，请先撤回不用的邀请。')
        db.execute(
            'INSERT INTO guest_invites (id, secret_hash, expires_at, created_at) VALUES (?, ?, ?, ?)',
            (invite_id, _digest(token), expires, now),
        )
    return {'id': invite_id, 'expires_at': expires, 'share_url': f'{public_url}/guest/#{token}'}


def list_invites() -> list[dict]:
    with _transaction() as db:
        _purge(db, int(time.time()))
        return [dict(row) for row in db.execute(
            'SELECT id, created_at, expires_at, sessions_created FROM guest_invites ORDER BY created_at DESC'
        )]


def revoke_invite(invite_id: str):
    with _transaction() as db:
        db.execute('DELETE FROM guest_invites WHERE id = ?', (invite_id,))


def open_guest_session(invite_token: str) -> dict:
    now = int(time.time())
    token = secrets.token_urlsafe(32)
    with _transaction() as db:
        _purge(db, now)
        invite = db.execute('SELECT * FROM guest_invites WHERE secret_hash = ?', (_digest(invite_token),)).fetchone()
        if invite is None:
            raise _unavailable()
        if invite['sessions_created'] >= 12:
            raise HTTPException(429, '该邀请的会话次数已用完。')
        expires = min(invite['expires_at'], now + 86400)
        db.execute('UPDATE guest_invites SET sessions_created = sessions_created + 1 WHERE id = ?', (invite['id'],))
        db.execute('INSERT INTO guest_sessions (secret_hash, invite_id, expires_at) VALUES (?, ?, ?)',
                   (_digest(token), invite['id'], expires))
    return {'session_token': token, 'expires_at': expires}


def _load_session(db, key: str, now: int):
    session = db.execute('''
        SELECT session.* FROM guest_sessions AS session
        JOIN guest_invites AS invite ON invite.id = session.invite_id
        WHERE session.secret_hash = ? AND session.expires_at > ? AND invite.expires_at > ?
    ''', (key, now, now)).fetchone()
    if session is None:
        raise _unavailable()
    return session


def complete_isolated_chat(prompt: str, conversation: list[dict[str, str]]) -> str:
    model_url = os.environ.get('PERSONAL_GUEST_MODEL_URL', '').strip().rstrip('/')
    model = os.environ.get('PERSONAL_GUEST_MODEL', '').strip()
    if not model_url or not model:
        raise HTTPException(503, '隔离聊天模型未配置。')
    key = os.environ.get('PERSONAL_GUEST_MODEL_KEY', '').strip()
    headers = {'Authorization': f'Bearer {key}'} if key else {}
    try:
        with httpx.Client(timeout=httpx.Timeout(20, connect=5), trust_env=False) as client:
            response = client.post(f'{model_url}/chat/completions', headers=headers, json={
                'model': model,
                'messages': [{'role': 'system', 'content': prompt}, *conversation],
                'max_tokens': 512,
            })
            response.raise_for_status()
            reply = response.json()['choices'][0]['message']['content']
        if isinstance(reply, str) and reply.strip():
            return reply.strip()[:3000]
    except (httpx.HTTPError, ValueError, KeyError, IndexError, TypeError):
        pass
    raise HTTPException(502, '隔离聊天模型暂不可用，请稍后重试。')


def guest_turn(session_token: str, text: str) -> str:
    key = _digest(session_token)
    turn_id = secrets.token_hex(16)
    now = int(time.time())
    with _transaction() as db:
        _purge(db, now)
        session = _load_session(db, key, now)
        if session['lease_until'] > now:
            raise HTTPException(409, '上一条消息仍在处理。')
        if session['turn_count'] >= 16:
            raise HTTPException(429, '本次访客会话已达到消息上限。')
        conversation = json.loads(session['messages'])[-10:] + [{'role': 'user', 'content': text}]
        db.execute('''UPDATE guest_sessions SET in_flight = ?, lease_until = ?, turn_count = turn_count + 1
                      WHERE secret_hash = ?''', (turn_id, now + 60, key))
    try:
        reply = complete_isolated_chat(GUEST_PROMPT, conversation)
    except Exception:
        with _transaction() as db:
            db.execute('UPDATE guest_sessions SET in_flight = NULL, lease_until = 0 WHERE secret_hash = ? AND in_flight = ?',
                       (key, turn_id))
        raise
    with _transaction() as db:
        session = _load_session(db, key, int(time.time()))
        if session['in_flight'] != turn_id:
            raise HTTPException(409, '该轮会话已失效。')
        conversation.append({'role': 'assistant', 'content': reply})
        db.execute('UPDATE guest_sessions SET messages = ?, in_flight = NULL, lease_until = 0 WHERE secret_hash = ?',
                   (json.dumps(conversation, ensure_ascii=False), key))
    return reply
