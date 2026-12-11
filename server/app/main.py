from contextlib import asynccontextmanager
import asyncio
import logging
from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from app.api.cloud_pc_routes import router as cloud_pc_router
from app.services.cloud_pc import cloud_pc
from app.api.routes import router as v1_router
from app.api.personal_routes import router as personal_router
from app.api.privacy_routes import LOCAL_ORIGIN_REGEX, private_request, router as privacy_router
from app.api.feishu_routes import router as feishu_router
from app.api.skill_routes import router as skill_router
from app.services.feishu_connector import OAuthCallbackLogFilter, credentials
from app.core.config import settings
from app.core.database import Base, SessionLocal, engine
from app.models.entities import seed_default_data
from app.services.agent_extensions import bailian_mcp
from app.services.amap_connector import amap_connector
from app.services.djh2_model_router import get_router_health_snapshot


@asynccontextmanager
async def lifespan(_: FastAPI):
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        seed_default_data(db)
    await asyncio.to_thread(cloud_pc.recover)
    await asyncio.to_thread(bailian_mcp.tools)
    if amap_connector.configured:
        await asyncio.to_thread(amap_connector.verify)
    yield


app = FastAPI(
    title=settings.app_name,
    version="3.0.0",
    description="Samesoul 3.0 个人 Agent 生产后端（FastAPI + LangGraph + Seedance 2.5 全模态视频生成 + 实时气象）",
    lifespan=lifespan,
)


@app.middleware("http")
async def allow_private_network_access(request: Request, call_next) -> Response:
    if not private_request(request):
        return Response('私人小同仅允许从本机直接访问。', status_code=403, headers={'Cache-Control': 'no-store'})
    if credentials()[1] and request.url.path.startswith('/v1'):
        origin = request.headers.get('origin')
        allowed = {'http://127.0.0.1:8766', 'http://127.0.0.1:8000', 'http://localhost:8766', 'http://localhost:8000'}
        if request.url.hostname not in {'127.0.0.1', 'localhost', 'testserver'} or (origin and origin not in allowed):
            return Response('飞书个人账号仅允许本机 Samesoul 页面访问', status_code=403)
    if request.method == "OPTIONS" and request.headers.get("access-control-request-private-network") == "true":
        resp = Response(status_code=204)
        resp.headers["Access-Control-Allow-Origin"] = request.headers.get("origin", "*")
        resp.headers["Access-Control-Allow-Methods"] = "*"
        resp.headers["Access-Control-Allow-Headers"] = "*"
        resp.headers["Access-Control-Allow-Private-Network"] = "true"
        return resp
    response = await call_next(request)
    response.headers["Access-Control-Allow-Private-Network"] = "true"
    response.headers['Cache-Control'] = 'no-store'
    return response


app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=LOCAL_ORIGIN_REGEX,
    allow_methods=["*"],
    allow_headers=["*"],
)

# 挂载本地持久化视频/尾帧/生成图静态服务（原生支持 HTTP Range 拖动播放）
app.mount("/media", StaticFiles(directory=str(settings.media_store_dir)), name="media")

app.include_router(v1_router)
app.include_router(personal_router)
app.include_router(privacy_router)
app.include_router(cloud_pc_router)
app.include_router(feishu_router)
app.include_router(skill_router)
logging.getLogger("uvicorn.access").addFilter(OAuthCallbackLogFilter())


@app.get("/health")
def health_check() -> dict[str, object]:
    return {
        "status": "healthy",
        "service": settings.app_name,
        "engine": (
            f"FastAPI + LangGraph + djh2-router({settings.samesoul_strong_model}) "
            f"+ {settings.samesoul_embedding_model} + {settings.samesoul_image_gen_model} + {settings.seedance_model}"
        ),
        "weather_provider": "QWeather" if settings.qweather_api_key else "Open-Meteo",
        "search_provider": "Bocha" if settings.bocha_api_key else "disabled",
        "router_health": get_router_health_snapshot(),
    }
