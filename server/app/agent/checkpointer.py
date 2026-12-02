import sqlite3
from typing import Any
from langgraph.checkpoint.base import BaseCheckpointSaver
from langgraph.checkpoint.sqlite import SqliteSaver
from app.core.config import _SERVER_ROOT, settings

_CHECKPOINTER_INSTANCE: BaseCheckpointSaver | None = None
_CHECKPOINTER_NAME: str = "Uninitialized"


def get_checkpointer() -> tuple[BaseCheckpointSaver, str]:
    """
    初始化并返回持久化的 LangGraph Checkpointer：
    - 当 DATABASE_URL 为 PostgreSQL 时，启用生产级 PostgresSaver 并自动建表 (setup)；
    - 当 DATABASE_URL 为 SQLite 时，启用本地持久化 SqliteSaver（零配置开箱即用，重启进程不丢 thread 状态）。
    """
    global _CHECKPOINTER_INSTANCE, _CHECKPOINTER_NAME
    if _CHECKPOINTER_INSTANCE is not None:
        return _CHECKPOINTER_INSTANCE, _CHECKPOINTER_NAME

    db_url = settings.database_url.strip()
    if db_url.startswith("postgres"):
        import psycopg
        from psycopg.rows import dict_row
        from langgraph.checkpoint.postgres import PostgresSaver

        pg_dsn = db_url.replace("postgresql+psycopg://", "postgresql://").replace(
            "postgresql+asyncpg://", "postgresql://"
        )
        conn = psycopg.connect(pg_dsn, autocommit=True, prepare_threshold=0, row_factory=dict_row)
        saver = PostgresSaver(conn)
        saver.setup()
        _CHECKPOINTER_INSTANCE = saver
        _CHECKPOINTER_NAME = "PostgresSaver (PostgreSQL)"
        return _CHECKPOINTER_INSTANCE, _CHECKPOINTER_NAME

    ckpt_path = _SERVER_ROOT / "samesoul3_checkpoints.db"
    sqlite_conn = sqlite3.connect(str(ckpt_path), check_same_thread=False)
    saver = SqliteSaver(sqlite_conn)
    saver.setup()
    _CHECKPOINTER_INSTANCE = saver
    _CHECKPOINTER_NAME = "SqliteSaver (Persistent Local · PostgresSaver Ready)"
    return _CHECKPOINTER_INSTANCE, _CHECKPOINTER_NAME


def list_thread_checkpoints(thread_id: str, limit: int = 10) -> list[dict[str, Any]]:
    saver, backend_name = get_checkpointer()
    cfg = {"configurable": {"thread_id": thread_id}}
    items: list[dict[str, Any]] = []
    for tup in saver.list(cfg, limit=limit):
        ckpt = tup.checkpoint or {}
        meta = tup.metadata or {}
        parent_cfg = tup.parent_config or {}
        parent_id = parent_cfg.get("configurable", {}).get("checkpoint_id")
        items.append(
            {
                "checkpoint_id": ckpt.get("id"),
                "parent_checkpoint_id": parent_id,
                "ts": ckpt.get("ts"),
                "step": meta.get("step"),
                "source": meta.get("source"),
                "backend": backend_name,
                "channel_keys": list((ckpt.get("channel_values") or {}).keys()),
            }
        )
    return items
