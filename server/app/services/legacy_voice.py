"""Reuse djh2's authenticated voice services. Credentials stay on the API host."""
from urllib.parse import urlsplit
import httpx
from fastapi import HTTPException
from app.core.config import settings


def configured() -> bool:
    return bool(settings.legacy_voice_base_url.strip() and settings.legacy_voice_token.strip())


def request(method: str, path: str, **kwargs):
    if not configured():
        raise HTTPException(503, '尚未配置旧版语音服务和账号授权')
    base = settings.legacy_voice_base_url.strip().rstrip('/')
    parsed = urlsplit(base)
    local = parsed.hostname in {'localhost', '127.0.0.1', '::1'}
    if parsed.username or parsed.password or parsed.query or parsed.fragment or not parsed.hostname or (parsed.scheme != 'https' and not (local and parsed.scheme == 'http')):
        raise HTTPException(503, '语音服务地址需使用 HTTPS 或本机 HTTP')
    try:
        with httpx.Client(timeout=60, follow_redirects=False, trust_env=False) as client:
            response = client.request(method, base + path, headers={'Authorization': 'Bearer ' + settings.legacy_voice_token.strip()}, **kwargs)
        if response.status_code in {401, 403}:
            raise HTTPException(401, '旧版语音服务账号授权已失效，请更新授权')
        if response.status_code >= 400 or response.is_redirect:
            raise HTTPException(502, '旧版语音服务暂不可用，请稍后重试')
        body = response.json()
        if not isinstance(body, dict):
            raise ValueError()
        if body.get('code') in {401, 403}:
            raise HTTPException(401, '旧版语音服务账号授权已失效，请更新授权')
        if body.get('code') != 200:
            raise HTTPException(502, '旧版语音服务未成功完成操作')
        return body.get('data')
    except (httpx.HTTPError, ValueError):
        raise HTTPException(502, '旧版语音服务连接或响应异常，请稍后重试') from None
