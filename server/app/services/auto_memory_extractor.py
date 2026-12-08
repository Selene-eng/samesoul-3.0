from __future__ import annotations

import json
import re
import threading
from typing import Any
from sqlalchemy.orm import Session
from app.core.database import SessionLocal
from app.models.entities import UserProfile
from app.services.djh2_model_router import complete_djh2_llm
from app.services.live_weather import is_weather_query
from app.services.memory_rag import sanitize_wiki_about, upsert_deduplicated_memory_note

_TRIVIAL_SHORT = {
    "好", "好的", "行", "可以", "嗯", "哦", "谢谢", "收到", "明白", "继续", "你好", "在吗", "早安", "晚安", "哈哈", "ok",
}

_FACT_SIGNAL_WORDS = (
    "我", "我家", "我们", "老婆", "老公", "爸", "妈", "孩子", "女儿", "儿子", "朋友", "同事", "老板", "客户", "经理",
    "养了", "叫", "住在", "搬到", "在做", "负责", "准备", "计划", "打算", "下周", "下个月", "明天", "后天", "周五", "月底", "年底",
    "喜欢", "讨厌", "习惯", "不吃", "忌口", "过敏", "不能", "偏好", "生日", "纪念日", "目标", "正在", "出差", "面试", "旅游",
)

_FOLDER_MAPPING: dict[str, tuple[str, str, str]] = {
    "about": ("mf_about", "关于我与偏好", "🔒 仅个人主对话可读"),
    "person": ("mf_about", "人物页", "🔒 家庭与人脉档案"),
    "preference": ("mf_pref", "preferences · 偏好与工具", "🔒 仅个人主对话可读"),
    "matter": ("mf_journal", "journal · 纪实与调研", "🔒 近期事项与行程"),
}


def should_admit_for_auto_memory(
    *,
    session_id: str,
    user_text: str,
    is_side_chat: bool,
) -> bool:
    """
    毫秒级硬规则准入预筛（对齐 samesoul-djh2 CandidateMemoryAdmission）：
    - 无痕旁聊、压测/冒烟临时会话、纯问候、查天气、纯指令（如定闹钟/画图/订个票）直接跳过，零 LLM 消耗；
    - 仅当用户话语中包含个人事实、人际关系、偏好习惯或未来行程信号时放行进入异步提炼。
    """
    if is_side_chat:
        return False
    if session_id.startswith(("smoke_", "bench_", "test_", "fast_")):
        return False

    t = user_text.strip()
    if t.startswith("【引用卡片：") and "】\n" in t:
        t = t.split("】\n", 1)[1].strip()
    if len(t) < 6 or t.lower() in _TRIVIAL_SHORT:
        return False
    if is_weather_query(t):
        return False
    # 已经由显式工具处理过的指令无需重复异步抽取
    if any(k in t for k in ("以后叫我", "改称呼", "忘掉", "别记", "删除记忆", "画一张", "生成视频", "订个票")):
        return False
    # 纯客观百科提问（带问号且不含第一人称/关系词）跳过
    if (t.endswith("?") or t.endswith("？") or any(q in t for q in ("什么是", "为什么", "等于多少", "怎么写"))) and not any(
        p in t for p in ("我", "咱", "家里", "爸", "妈")
    ):
        return False

    return any(w in t for w in _FACT_SIGNAL_WORDS)


def _extract_candidates_via_rules(user_text: str) -> list[dict[str, str]]:
    """当云端模型不可达或单测离线时的确定性高置信事实提炼兜底。"""
    t = user_text.strip()
    items: list[dict[str, str]] = []

    # 宠物/家庭事实（如“我家养了一只布偶猫叫团子”）
    m_pet = re.search(r"(我家|家里|我)?养了[^，。！？\n]{1,18}", t)
    if m_pet:
        items.append(
            {
                "category": "about",
                "tense": "现在",
                "title": "家庭与宠物记录",
                "content": m_pet.group(0).strip(),
            }
        )

    # 过敏/忌口/饮食偏好
    m_diet = re.search(r"(我对[^，。！？\n]{1,18}过敏|我不吃[^，。！？\n]{1,15}|我平时喜欢[^，。！？\n]{2,20})", t)
    if m_diet:
        items.append(
            {
                "category": "preference",
                "tense": "现在",
                "title": "饮食与生活偏好",
                "content": m_diet.group(0).strip(),
            }
        )

    # 未来出差/行程/重要节点（如“下周五我要去深圳出差拜访客户”）
    m_trip = re.search(
        r"((?:下周[一二三四五六日天]?|下个月|本周末|明天|后天|月底|年底)[^，。！？\n]{2,28}(?:出差|旅游|面试|汇报|开会|体检|搬家|回老家|拜访[^，。！？\n]{0,8}))",
        t,
    )
    if m_trip:
        items.append(
            {
                "category": "matter",
                "tense": "未来",
                "title": "近期行程与重要安排",
                "content": m_trip.group(1).strip(),
            }
        )

    return items


def _parse_llm_memory_json(raw_text: str) -> list[dict[str, str]]:
    if not raw_text:
        return []
    cleaned = raw_text.strip()
    if "```" in cleaned:
        m = re.search(r"```(?:json)?\s*(\{.*?\})\s*```", cleaned, flags=re.DOTALL)
        if m:
            cleaned = m.group(1)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start < 0 or end <= start:
        return []
    try:
        obj = json.loads(cleaned[start : end + 1])
    except json.JSONDecodeError:
        return []
    raw_list = obj.get("memories")
    if not isinstance(raw_list, list):
        return []

    valid: list[dict[str, str]] = []
    for entry in raw_list[:3]:
        if not isinstance(entry, dict):
            continue
        title = str(entry.get("title") or "").strip()
        content = str(entry.get("content") or "").strip()
        cat = str(entry.get("category") or "about").strip().lower()
        tense = str(entry.get("tense") or "现在").strip()
        if cat not in _FOLDER_MAPPING:
            cat = "about"
        if tense not in ("现在", "未来"):
            tense = "现在"
        if len(content) >= 4 and title:
            valid.append({"category": cat, "tense": tense, "title": title[:40], "content": content[:180]})
    return valid


def extract_and_persist_turn_memories(
    db: Session,
    *,
    user_text: str,
    assistant_text: str = "",
    use_cloud_llm: bool = True,
) -> list[dict[str, Any]]:
    """
    从单轮对话中提炼高价值个人长期记忆并幂等去重落库（同步函数，供后台线程或单测直接调用）。
    """
    from app.services.personal_features import memory_enabled
    if not memory_enabled(db):
        return []
    clean_u = user_text.strip()
    if clean_u.startswith("【引用卡片：") and "】\n" in clean_u:
        clean_u = clean_u.split("】\n", 1)[1].strip()

    extracted: list[dict[str, str]] = []
    if use_cloud_llm:
        sys_prompt = (
            "你是 Samesoul 长期记忆提炼器。请判断用户这句话是否包含值得跨对话长期记住的【个人真实事实、人际关系、长期偏好/忌口、或明确的未来行程/目标】。\n"
            "严格规则：\n"
            "1. 只提取用户明确说出的事实，严禁脑补猜测；若只是闲聊、临时提问、查天气、要方案，返回空数组 `{\"memories\": []}`。\n"
            "2. 最多提取 2 条，输出纯 JSON，格式：\n"
            "{\"memories\": [{\"category\": \"about|person|preference|matter\", \"tense\": \"现在|未来\", \"title\": \"简短标题(4-12字)\", \"content\": \"第一人称或客观精炼事实陈述\"}]}"
        )
        res = complete_djh2_llm(
            user_text=clean_u,
            messages=[
                {"role": "system", "content": sys_prompt},
                {"role": "user", "content": f"用户原话：{clean_u}\n助手回复参考：{assistant_text[:120]}"},
            ],
            requested_model="deepseek-v4.1-flash",
        )
        if res and res.get("content"):
            extracted = _parse_llm_memory_json(res["content"])

    if not memory_enabled(db):
        return []
    if not extracted:
        extracted = _extract_candidates_via_rules(clean_u)

    if not extracted:
        return []

    profile = db.get(UserProfile, "default_user")
    saved: list[dict[str, Any]] = []
    for item in extracted:
        if not memory_enabled(db):
            break
        folder_id, folder_name, scope_lock = _FOLDER_MAPPING.get(item["category"], _FOLDER_MAPPING["about"])
        note, created_new = upsert_deduplicated_memory_note(
            db=db,
            folder_id=folder_id,
            folder_name=folder_name,
            scope_lock=scope_lock,
            tense=item["tense"],
            title=item["title"],
            content=item["content"],
            origin_hint="对话后 AI 自动提炼沉淀",
        )
        if profile is not None and item["category"] in ("about", "preference"):
            profile.wiki_about = sanitize_wiki_about(profile.wiki_about, new_clause=item["content"])
            db.commit()
        saved.append(
            {
                "id": note.id,
                "folder_id": note.folder_id,
                "title": note.title,
                "content": note.content,
                "created_new": created_new,
            }
        )
    return saved


def _bg_extract_worker(user_text: str, assistant_text: str) -> None:
    try:
        with SessionLocal() as db:
            extract_and_persist_turn_memories(
                db=db,
                user_text=user_text,
                assistant_text=assistant_text,
                use_cloud_llm=True,
            )
    except Exception:
        pass


def schedule_post_turn_memory_extraction(
    *,
    session_id: str,
    user_text: str,
    assistant_text: str,
    is_side_chat: bool,
) -> bool:
    """在主对话落库完成后异步触发后台记忆提炼，对聊天响应延迟影响为 0ms。"""
    if not should_admit_for_auto_memory(
        session_id=session_id,
        user_text=user_text,
        is_side_chat=is_side_chat,
    ):
        return False
    threading.Thread(
        target=_bg_extract_worker,
        args=(user_text, assistant_text),
        daemon=True,
    ).start()
    return True
