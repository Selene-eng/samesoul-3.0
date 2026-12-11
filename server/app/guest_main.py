import asyncio
import logging
import sqlite3
from contextlib import asynccontextmanager, suppress

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from fastapi.exceptions import RequestValidationError

from app.api.guest_routes import router
from app.services.guest_agent import purge_expired


async def _cleanup():
    while True:
        try:
            await asyncio.to_thread(purge_expired)
        except (OSError, sqlite3.Error):
            logging.getLogger(__name__).warning('Guest storage unavailable during cleanup')
        await asyncio.sleep(300)


@asynccontextmanager
async def lifespan(_):
    cleaner = asyncio.create_task(_cleanup())
    try:
        yield
    finally:
        cleaner.cancel()
        with suppress(asyncio.CancelledError):
            await cleaner


app = FastAPI(title='访客小同', docs_url=None, redoc_url=None, openapi_url=None, lifespan=lifespan)
app.include_router(router)


@app.exception_handler(RequestValidationError)
async def invalid_request(_, __):
    return JSONResponse({'detail': '请求格式不正确。'}, status_code=422)


@app.middleware('http')
async def guest_headers(request: Request, call_next):
    length = request.headers.get('content-length', '')
    if request.method == 'POST' and (not length.isdecimal() or len(length) > 6 or int(length) > 16000):
        response = JSONResponse({'detail': '请求过大或不完整。'}, status_code=413)
    else:
        response = await call_next(request)
    response.headers.update({
        'Cache-Control': 'no-store',
        'Referrer-Policy': 'no-referrer',
        'X-Content-Type-Options': 'nosniff',
        'X-Frame-Options': 'DENY',
        'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'",
    })
    return response
