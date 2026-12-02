from contextlib import asynccontextmanager
from fastapi import FastAPI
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
    description="Samesoul 3.0 个人 Agent 生产后端（FastAPI + LangGraph 五维上下文编排 + Sentinel 门禁 + 范围锁 RAG）",
    lifespan=lifespan,
)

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
    return {"status": "healthy", "service": settings.app_name, "engine": "FastAPI + LangGraph"}
