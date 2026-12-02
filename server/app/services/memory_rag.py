from sqlalchemy import select
from sqlalchemy.orm import Session
from app.models.entities import MemoryNoteRecord, RuleRecord, UserProfile


def retrieve_scope_locked_context(
    db: Session,
    query: str,
    recent_texts: list[str],
    quoted_context: str | None = None,
    profile: UserProfile | None = None,
) -> list[str]:
    """
    范围锁记忆 RAG 检索（生产 SQL 强制过滤）：
    1. 严禁召回 tense == '过去' 的历史归档，防止过时信息污染推理；
    2. 保留每条记录的 🔒 范围锁标识，供 LangGraph 节点与链路透视抽屉审计；
    3. 优先注入当前引用卡片上下文。
    """
    hits: list[str] = []
    if quoted_context:
        hits.append(f"[当前引用上下文] {quoted_context[:180]}")

    combined = f"{query} {' '.join(recent_texts)}".lower()

    stmt = select(MemoryNoteRecord).where(MemoryNoteRecord.tense != "过去")
    notes = db.scalars(stmt).all()

    for note in notes:
        haystack = f"{note.title} {note.content}".lower()
        tokens = [t for t in ("妈妈", "王经理", "报价", "面试", "求职", "餐厅", "吃饭", "偏好") if t in combined]
        if any(tok in haystack for tok in tokens) or (len(query) >= 2 and query[:2].lower() in haystack):
            hits.append(f"[{note.folder_name} · {note.tense}时态 · {note.scope_lock}] {note.title}：{note.content}")

    if profile and profile.health_data_connected and any(k in combined for k in ("睡", "健康", "累", "hrv", "咖啡", "跑")):
        hits.append("[健康生理上下文 · 🔒端侧隔离] 昨晚睡眠 5小时40分，静息心率 68次/分，HRV 42ms（偏紧），今日步数 6,840步")

    if not hits:
        hits.append("[常驻空间上下文] 活跃空间：求职、减重与作息调整 · 已严格过滤「过去」时态档案")

    return hits


def load_active_preference_memory(db: Session, profile: UserProfile, is_side_chat: bool) -> list[str]:
    rules = db.scalars(
        select(RuleRecord).where(RuleRecord.enabled.is_(True), RuleRecord.category != "observing")
    ).all()
    return [
        f"专属称呼设定：称呼用户为「{profile.preferred_title}」",
        f"常驻关于我：{profile.wiki_about}",
        f"生效提醒规则（{len(rules)} 条）：" + "；".join(r.title for r in rules),
        f"早晚简报节律：早报 {profile.morning_brief_schedule} | 晚报 {profile.evening_brief_schedule}",
        f"思考档位：{profile.thinking_mode} · 会话模式：{'无痕旁聊（禁写长期记忆）' if is_side_chat else '主对话（允许记忆演进）'}",
    ]
