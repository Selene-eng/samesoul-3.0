"""本机个人账号授权入口；不暴露客户端密钥或令牌。"""
from html import escape
from fastapi import APIRouter, Request, HTTPException
from fastapi.responses import HTMLResponse, RedirectResponse

from app.services.feishu_connector import FeishuError, feishu_connector

router = APIRouter(prefix='/v1/connectors/cld_lark', tags=['feishu-oauth'])
COOKIE = 'samesoul_feishu_oauth'
COOKIE_PATH = '/v1/connectors/cld_lark'
HEADERS = {'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer',
           'Content-Security-Policy': "default-src 'none'; frame-ancestors 'none'"}


def _local(request):
    if request.client is None or request.client.host not in ('127.0.0.1', '::1', 'testclient') or request.url.hostname not in ('127.0.0.1', 'localhost', 'testserver'):
        raise HTTPException(403, '当前飞书授权仅支持本机个人开发环境')


@router.get('/authorize')
def authorize(request: Request):
    _local(request)
    try:
        url, cookie = feishu_connector.begin()
    except FeishuError as error:
        return HTMLResponse('<h1>飞书尚未配置</h1><p>' + escape(str(error)) + '</p>', status_code=409, headers=HEADERS)
    response = RedirectResponse(url, status_code=302, headers=HEADERS)
    response.set_cookie(COOKIE, cookie, max_age=600, httponly=True, samesite='lax', path=COOKIE_PATH)
    return response


@router.get('/callback')
def callback(request: Request, state: str = '', code: str | None = None, error: str | None = None):
    _local(request)
    try:
        status = feishu_connector.callback(state, request.cookies.get(COOKIE), code, error)
        if status['connected']:
            title, message, code_status = '飞书已连接', '已完成本人授权和真实日历读取验证。请回到 Samesoul 刷新连接状态。', 200
        else:
            title, message, code_status = '已收到授权，业务验证尚未通过', status['message'], 409
    except FeishuError as failure:
        title, message, code_status = '飞书授权未完成', str(failure), 400
    response = HTMLResponse('<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>' + escape(title) +
                            '</title><h1>' + escape(title) + '</h1><p>' + escape(message) + '</p><a href="http://127.0.0.1:8766">返回 Samesoul</a></html>',
                            status_code=code_status, headers=HEADERS)
    response.delete_cookie(COOKIE, path=COOKIE_PATH)
    return response
