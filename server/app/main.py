from contextlib import asynccontextmanager
from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from app.api.routes import router as v1_router
from app.core.config import settings
from app.core.database import Base, SessionLocal, engine
from app.models.entities import seed_default_data


@asynccontextmanager
async def lifespan(_: FastAPI):
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        seed_default_data(db)
    yield


app = FastAPI(
    title=settings.app_name,
    version="3.0.0",
    description="Samesoul 3.0 个人 Agent 生产后端（FastAPI + LangGraph + 实时气象检索 + 本地/云端大模型流式推理）",
    lifespan=lifespan,
)


@app.middleware("http")
async def allow_private_network_access(request: Request, call_next) -> Response:
    if request.method == "OPTIONS" and request.headers.get("access-control-request-private-network") == "true":
        resp = Response(status_code=204)
        resp.headers["Access-Control-Allow-Origin"] = request.headers.get("origin", "*")
        resp.headers["Access-Control-Allow-Methods"] = "*"
        resp.headers["Access-Control-Allow-Headers"] = "*"
        resp.headers["Access-Control-Allow-Private-Network"] = "true"
        return resp
    response = await call_next(request)
    response.headers["Access-Control-Allow-Private-Network"] = "true"
    return response


app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(v1_router)


@app.get("/health")
def health_check() -> dict[str, str]:
    return {
        "status": "healthy",
        "service": settings.app_name,
        "engine": f"FastAPI + LangGraph + {settings.ollama_model}",
    }
