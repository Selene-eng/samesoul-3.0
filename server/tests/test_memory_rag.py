from sqlalchemy import delete
from app.core.database import Base, SessionLocal, engine
from app.models.entities import MemoryNoteRecord, UserProfile, seed_default_data
from app.services.memory_rag import (
    forget_matching_memories,
    retrieve_scope_locked_context,
    sanitize_wiki_about,
    upsert_deduplicated_memory_note,
)


def test_sanitize_wiki_about_strips_title_spam_and_deduplicates():
    dirty = (
        "上海产品经理，习惯直给结论少废话，正在推进年底换工作与作息调整。"
        "（偏好称呼：皇上）（偏好称呼：皇上）（偏好称呼：皇上）；"
        "喜欢喝冰美式；我喜欢喝冰美式咖啡"
    )
    cleaned = sanitize_wiki_about(dirty, new_clause="喜欢喝冰美式")
    assert "偏好称呼" not in cleaned
    assert cleaned.count("冰美式") == 1
    assert "冰美式咖啡" in cleaned


def test_memory_dedup_semantic_recall_and_forget():
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        seed_default_data(db)
        db.execute(delete(MemoryNoteRecord).where(MemoryNoteRecord.folder_id == "mf_health_test"))
        db.commit()
        profile = db.get(UserProfile, "default_user")
        assert profile is not None

        n1, created1 = upsert_deduplicated_memory_note(
            db,
            folder_id="mf_health_test",
            folder_name="饮食与过敏",
            scope_lock="🔒 个人健康档案",
            tense="现在",
            title="食物过敏禁忌",
            content="我对芒果和花生严重过敏，点外卖和订餐厅绝不能放花生碎",
            origin_hint="单测录入",
        )
        assert created1 is True

        # 再次写入高度重合的同一事实应触发幂等合并而非重复插入
        n2, created2 = upsert_deduplicated_memory_note(
            db,
            folder_id="mf_health_test",
            folder_name="饮食与过敏",
            scope_lock="🔒 个人健康档案",
            tense="现在",
            title="食物过敏禁忌",
            content="我对芒果和花生严重过敏",
            origin_hint="单测重复录入",
        )
        assert created2 is False
        assert n2.id == n1.id

        # 检索非硬编码关键词（「花生过敏 / 芒果」）必须精准召回
        recalled = retrieve_scope_locked_context(
            db=db,
            query="晚上点东南亚菜有什么忌口要注意吗？记得花生芒果这些",
            recent_texts=[],
            profile=profile,
        )
        assert any("芒果和花生严重过敏" in item for item in recalled)

        # 执行遗忘后必须转入「过去」时态且不再被 RAG 召回
        archived = forget_matching_memories(db, profile, "忘掉芒果和花生过敏")
        assert archived >= 1
        recalled_after = retrieve_scope_locked_context(
            db=db,
            query="花生和芒果忌口",
            recent_texts=[],
            profile=profile,
        )
        assert not any("芒果和花生严重过敏" in item for item in recalled_after)
        db.execute(delete(MemoryNoteRecord).where(MemoryNoteRecord.folder_id == "mf_health_test"))
        db.commit()
