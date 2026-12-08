from __future__ import annotations

from collections import OrderedDict
from datetime import datetime, timezone
import json
import math
import re
import threading
import time
import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.core.config import settings
from app.models.entities import MemoryNoteRecord, RuleRecord, UserProfile

_EMBED_LOCK = threading.Lock()
_EMBED_CACHE: OrderedDict[str, list[float]] = OrderedDict()
_EMBED_MAX_CACHE = 512
_EMBED_CLIENT = httpx.Client(
    timeout=httpx.Timeout(connect=2.2, read=3.5, write=3.0, pool=2.0),
    trust_env=False,
    limits=httpx.Limits(max_keepalive_connections=8, max_connections=16, keepalive_expiry=45.0),
)

_STOP_CHARS = set("的了是在我有和就都而及与着或一个把被让给向从到对在呢吗吧啊呀哦哈，。！？、；：“”‘’（）()[]【】 \t\n")


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _norm_clause(s: str) -> str:
    cleaned = re.sub(r"[（(]\s*偏好称呼[:：][^）)]+[）)]", "", s)
    cleaned = re.sub(r"\s+", " ", cleaned).strip(" ；;，,。")
    return cleaned


def sanitize_wiki_about(raw_wiki: str, new_clause: str | None = None, remove_keyword: str | None = None) -> str:
    """
    幂等清洗与去重 `UserProfile.wiki_about`：
    1. 彻底剥离历史遗留的重复 `（偏好称呼：xxx）` 尾巴（称呼已由独立字段 `preferred_title` 承载）；
    2. 按分号拆分子句，剔除重复或高度包含的冗余偏好，可选追加新偏好或按关键词移除遗忘项。
    """
    base = re.sub(r"[（(]\s*偏好称呼[:：][^）)]+[）)]", "", raw_wiki or "")
    raw_parts = [p.strip(" ；;，,。") for p in re.split(r"[；;\n]+", base) if p.strip(" ；;，,。")]
    if new_clause:
        nc = _norm_clause(new_clause)
        if nc:
            raw_parts.append(nc)

    kept: list[str] = []
    rm_norm = _norm_clause(remove_keyword).lower() if remove_keyword else ""

    for part in raw_parts:
        p_norm = _norm_clause(part)
        if not p_norm:
            continue
        p_low = p_norm.lower()
        if rm_norm and (rm_norm in p_low or _lexical_similarity(rm_norm, p_low) >= 0.55):
            continue

        duplicate_idx: int | None = None
        for idx, existing in enumerate(kept):
            ex_low = existing.lower()
            if p_low == ex_low or p_low in ex_low:
                duplicate_idx = -1  # 已有更完整表述，跳过当前
                break
            if ex_low in p_low or _lexical_similarity(p_low, ex_low) >= 0.78:
                duplicate_idx = idx  # 用当前更新、更完整的表述替换旧句
                break

        if duplicate_idx == -1:
            continue
        if duplicate_idx is not None:
            kept[duplicate_idx] = p_norm
        else:
            kept.append(p_norm)

    return "；".join(kept[:12]) if kept else "习惯直给结论少废话。"


def _char_ngrams(text: str) -> set[str]:
    compact = "".join(ch for ch in text.lower() if ch not in _STOP_CHARS)
    if not compact:
        return set()
    if len(compact) == 1:
        return {compact}
    grams = {compact[i : i + 2] for i in range(len(compact) - 1)}
    # 补充英文/数字完整词元（如 hrv / ldl / mu5101）
    for word in re.findall(r"[a-z0-9]{2,}", text.lower()):
        grams.add(word)
    return grams


def _lexical_similarity(a: str, b: str) -> float:
    ga = _char_ngrams(a)
    gb = _char_ngrams(b)
    if not ga or not gb:
        return 0.0
    inter = len(ga & gb)
    if inter == 0:
        return 0.0
    dice = (2.0 * inter) / (len(ga) + len(gb))
    recall_q = inter / len(ga)
    return 0.55 * recall_q + 0.45 * dice


def _query_doc_lexical_score(query: str, doc: str) -> float:
    """针对长口语查询检索记忆条目的字面得分：兼顾双字实体词命中数与整体重合度。"""
    gq = _char_ngrams(query)
    gd = _char_ngrams(doc)
    if not gq or not gd:
        return 0.0
    inter = gq & gd
    if not inter:
        return 0.0
    base = _lexical_similarity(query, doc)
    # 命中每个双字实词（如“花生”“芒果”“王经理”“面试”）给予实体加权，防止被口语长句稀释
    entity_boost = min(0.54, len(inter) * 0.14)
    return min(1.0, max(base, 0.45 * base + entity_boost))


def _cosine_similarity(v1: list[float], v2: list[float]) -> float:
    if not v1 or not v2 or len(v1) != len(v2):
        return 0.0
    dot = sum(x * y for x, y in zip(v1, v2))
    n1 = math.sqrt(sum(x * x for x in v1))
    n2 = math.sqrt(sum(y * y for y in v2))
    if n1 <= 1e-9 or n2 <= 1e-9:
        return 0.0
    return dot / (n1 * n2)


def _cache_get(text: str) -> list[float] | None:
    with _EMBED_LOCK:
        vec = _EMBED_CACHE.get(text)
        if vec is not None:
            _EMBED_CACHE.move_to_end(text)
        return vec


def _cache_put(text: str, vec: list[float]) -> None:
    with _EMBED_LOCK:
        _EMBED_CACHE[text] = vec
        _EMBED_CACHE.move_to_end(text)
        while len(_EMBED_CACHE) > _EMBED_MAX_CACHE:
            _EMBED_CACHE.popitem(last=False)


def compute_embeddings_batch(texts: list[str]) -> list[list[float]] | None:
    """
    调用阿里云百炼 `text-embedding-v3` 批量计算 512 维语义向量（带进程内 LRU 缓存与超时无感降级）。
    """
    api_key = settings.resolved_dashscope_key
    if not api_key or not texts:
        return None

    cleaned_inputs = [t.strip()[:1200] or " " for t in texts]
    results: list[list[float] | None] = [None] * len(cleaned_inputs)
    missing_indices: list[int] = []
    missing_texts: list[str] = []

    for idx, txt in enumerate(cleaned_inputs):
        cached = _cache_get(txt)
        if cached is not None:
            results[idx] = cached
        else:
            missing_indices.append(idx)
            missing_texts.append(txt)

    if missing_texts:
        url = f"{settings.samesoul_llm_dashscope_base_url.rstrip('/')}/embeddings"
        try:
            resp = _EMBED_CLIENT.post(
                url,
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {api_key}",
                },
                json={
                    "model": settings.samesoul_embedding_model or "text-embedding-v3",
                    "input": missing_texts,
                    "dimensions": 512,
                    "encoding_format": "float",
                },
            )
            if resp.status_code != 200:
                return None
            items = resp.json().get("data") or []
            if len(items) != len(missing_texts):
                return None
            items_sorted = sorted(items, key=lambda x: int(x.get("index", 0)))
            for m_pos, item in enumerate(items_sorted):
                emb = item.get("embedding")
                if not isinstance(emb, list) or not emb:
                    return None
                vec = [round(float(v), 6) for v in emb]
                orig_idx = missing_indices[m_pos]
                results[orig_idx] = vec
                _cache_put(cleaned_inputs[orig_idx], vec)
        except Exception:
            return None

    if any(r is None for r in results):
        return None
    return [r for r in results if r is not None]


def _load_note_embedding(note: MemoryNoteRecord) -> list[float] | None:
    raw = getattr(note, "embedding_json", None)
    if not raw:
        return None
    try:
        parsed = json.loads(raw)
        if isinstance(parsed, list) and parsed:
            return [float(x) for x in parsed]
    except Exception:
        pass
    return None


def upsert_deduplicated_memory_note(
    db: Session,
    *,
    folder_id: str,
    folder_name: str,
    scope_lock: str,
    tense: str,
    title: str,
    content: str,
    origin_hint: str,
) -> tuple[MemoryNoteRecord, bool]:
    """
    幂等去重写入记忆笔记：
    若同目录活跃笔记中已存在语义/字面高度重合 (`>= 0.74`) 的条目，则原地合并更新而不新增重复行。
    返回 `(record, created_new)`。
    """
    clean_title = title.strip() or "对话沉淀记忆"
    clean_content = _norm_clause(content) or content.strip()
    combined_new = f"{clean_title} {clean_content}"

    new_vecs = compute_embeddings_batch([combined_new])
    new_vec = new_vecs[0] if new_vecs else None
    new_emb_json = json.dumps(new_vec) if new_vec else None

    existing_notes = db.scalars(
        select(MemoryNoteRecord).where(
            MemoryNoteRecord.folder_id == folder_id,
            MemoryNoteRecord.tense != "过去",
        )
    ).all()

    for note in existing_notes:
        old_combined = f"{note.title} {note.content}"
        lex_sim = _lexical_similarity(combined_new, old_combined)
        vec_sim = 0.0
        if new_vec is not None:
            old_vec = _load_note_embedding(note)
            if old_vec is not None:
                vec_sim = _cosine_similarity(new_vec, old_vec)
        is_dup = (
            clean_content.lower() == note.content.strip().lower()
            or clean_content.lower() in note.content.strip().lower()
            or lex_sim >= 0.74
            or vec_sim >= 0.88
        )
        if is_dup:
            if len(clean_content) >= len(note.content.strip()):
                note.content = clean_content
            if clean_title != "对话自动沉淀偏好":
                note.title = clean_title
            note.tense = tense
            note.scope_lock = scope_lock
            note.origin_hint = origin_hint
            if new_emb_json:
                note.embedding_json = new_emb_json
            note.updated_at = _utc_now()
            db.commit()
            return note, False

    rec = MemoryNoteRecord(
        id=f"mn_{int(time.time() * 1000)}",
        folder_id=folder_id,
        folder_name=folder_name,
        scope_lock=scope_lock,
        tense=tense,
        title=clean_title,
        content=clean_content,
        origin_hint=origin_hint,
        embedding_json=new_emb_json,
        updated_at=_utc_now(),
    )
    db.add(rec)
    db.commit()
    return rec, True


def forget_matching_memories(db: Session, profile: UserProfile, target_phrase: str) -> int:
    """
    真实执行时态遗忘：
    将匹配的活跃 `MemoryNoteRecord` 标记为 `tense = '过去'`（RAG 永久过滤），并同步清洗 `wiki_about`。
    """
    cleaned_kw = re.sub(r"^(请|帮我|麻烦)?(忘掉|忘记|别记|删除记忆|抹掉)[:：\s]*", "", target_phrase.strip()).strip(" 。！!？?")
    if not cleaned_kw:
        cleaned_kw = target_phrase.strip()

    active_notes = db.scalars(select(MemoryNoteRecord).where(MemoryNoteRecord.tense != "过去")).all()
    archived_count = 0
    kw_low = cleaned_kw.lower()

    for note in active_notes:
        hay = f"{note.title} {note.content}".lower()
        if kw_low in hay or _lexical_similarity(kw_low, hay) >= 0.42:
            note.tense = "过去"
            note.scope_lock = "🔒 已归档历史"
            note.updated_at = _utc_now()
            archived_count += 1

    profile.wiki_about = sanitize_wiki_about(profile.wiki_about, remove_keyword=cleaned_kw)
    db.commit()
    return archived_count


def retrieve_scope_locked_context(
    db: Session,
    query: str,
    recent_texts: list[str],
    quoted_context: str | None = None,
    profile: UserProfile | None = None,
    top_k: int = 4,
    is_side_chat: bool = False,
) -> list[str]:
    """
    混合向量语义 + 字面二元语法范围锁 RAG 检索：
    1. SQL 硬过滤 `tense != '过去'`，杜绝已遗忘/过期信息回流；
    2. 自动为缺少向量的活跃记忆批量补齐百炼 `text-embedding-v3` 512 维向量并持久化落库；
    3. 采用 `0.68 * Cosine + 0.32 * Lexical` 混合重排召回 Top-K，断网/无 Key 环境自动平滑退回字面重排。
    """
    hits: list[str] = []
    if quoted_context:
        hits.append(f"[当前引用上下文] {quoted_context[:180]}")

    from app.services.personal_features import memory_enabled
    if is_side_chat or not memory_enabled(db):
        return hits

    clean_q = query.strip()
    recent_tail = " ".join(t.strip()[:80] for t in recent_texts[-2:] if t.strip())
    search_query = f"{clean_q} {recent_tail}".strip()

    notes = list(db.scalars(select(MemoryNoteRecord).where(MemoryNoteRecord.tense != "过去")).all())
    if notes and search_query:
        # 懒加载补齐尚未计算向量的活跃笔记（单次批量请求）
        unindexed = [n for n in notes if not getattr(n, "embedding_json", None)]
        if unindexed:
            batch_vecs = compute_embeddings_batch([f"{n.title} {n.content}" for n in unindexed])
            if batch_vecs and len(batch_vecs) == len(unindexed):
                for n_obj, vec in zip(unindexed, batch_vecs):
                    n_obj.embedding_json = json.dumps(vec)
                try:
                    db.commit()
                except Exception:
                    db.rollback()

        q_vecs = compute_embeddings_batch([clean_q or search_query])
        q_vec = q_vecs[0] if q_vecs else None

        scored: list[tuple[float, MemoryNoteRecord]] = []
        for note in notes:
            doc_text = f"{note.title} {note.content}"
            lex = max(
                _query_doc_lexical_score(clean_q, doc_text),
                0.75 * _query_doc_lexical_score(search_query, doc_text),
            )
            n_vec = _load_note_embedding(note) if q_vec is not None else None
            if q_vec is not None and n_vec is not None:
                cos = _cosine_similarity(q_vec, n_vec)
                score = 0.68 * cos + 0.32 * lex
                threshold = 0.31
            else:
                score = lex
                threshold = 0.16

            if score >= threshold:
                scored.append((score, note))

        scored.sort(key=lambda pair: pair[0], reverse=True)
        for score, note in scored[:top_k]:
            hits.append(
                f"[{note.folder_name} · {note.tense}时态 · {note.scope_lock}] {note.title}：{note.content}"
            )

    return hits


def load_active_preference_memory(db: Session, profile: UserProfile, is_side_chat: bool) -> list[str]:
    from app.services.personal_features import memory_enabled
    if is_side_chat or not memory_enabled(db):
        return []
    cleaned_about = sanitize_wiki_about(profile.wiki_about)
    if cleaned_about != (profile.wiki_about or ""):
        profile.wiki_about = cleaned_about
        try:
            db.commit()
        except Exception:
            db.rollback()

    rules = db.scalars(
        select(RuleRecord).where(RuleRecord.enabled.is_(True), RuleRecord.category != "observing")
    ).all()
    return [
        f"专属称呼设定：称呼用户为「{profile.preferred_title}」",
        f"常驻关于我：{cleaned_about}",
        f"生效提醒规则（{len(rules)} 条）：" + "；".join(r.title for r in rules),
        f"早晚简报节律：早报 {profile.morning_brief_schedule} | 晚报 {profile.evening_brief_schedule}",
        f"思考档位：{profile.thinking_mode} · 会话模式：{'无痕旁聊（禁写长期记忆）' if is_side_chat else '主对话（允许记忆演进）'}",
    ]
