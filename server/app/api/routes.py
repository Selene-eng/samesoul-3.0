import json
import time
from typing import Any
from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import Response, StreamingResponse
from sqlalchemy import delete, select
from sqlalchemy.orm import Session
from app.agent.checkpointer import get_checkpointer, list_thread_checkpoints
from app.agent.graph import run_samesoul_langgraph_turn, stream_samesoul_langgraph_turn
from app.agent.tools import match_media_preset
from app.core.database import get_db
from app.models.entities import (
    ApprovalRecord,
    ChatMessageRecord,
    ForYouRecord,
    GeneratedMediaRecord,
    MemoryNoteRecord,
    PromiseRecord,
    RuleRecord,
    ScheduledTaskRecord,
    UserProfile,
    VideoGenerationTaskRecord,
)
from app.schemas.api_schemas import (
    ApprovalResolveRequest,
    ChatTurnRequest,
    ChatTurnResponse,
    ForYouFeedbackRequest,
    MemoryNoteCreateRequest,
    MemoryNoteUpdateRequest,
    ProfileUpdateRequest,
    VideoTaskCreateRequest,
    VideoTaskPromoteDraftRequest,
    VideoTaskResponseSchema,
)
from app.services.memory_rag import compute_embeddings_batch, sanitize_wiki_about, upsert_deduplicated_memory_note
from app.services.phone_reminder_service import build_calendar_feed_ics, build_single_event_ics
from app.services.agent_extensions import integrations_catalog
from app.services.amap_connector import amap_connector, connector_statuses
from app.services.seedance_service import (
    VideoTaskCancellationError,
    apply_ark_webhook_payload,
    cancel_seedance_video_task,
    media_record_to_schema,
    refresh_seedance_task_once,
    submit_seedance_video_task,
    task_record_to_schema,
)
from app.services.seedance_validator import SeedanceValidationError

router = APIRouter(prefix="/v1", tags=["samesoul3"])


@router.get("/integrations")
def agent_integrations() -> dict:
    """仅返回连通状态和技能目录，不下发账号凭据。"""
    return integrations_catalog()


@router.post("/connectors/{connector_id}/verify")
def verify_connector(connector_id: str) -> dict:
    if connector_id == "aliyun_bailian_runtime":
        from app.services.agent_extensions import bailian_mcp
        return bailian_mcp.verify()
    if connector_id == "cld_lark":
        from app.services.feishu_connector import feishu_connector
        return feishu_connector.verify()
    if connector_id == "cld_amap":
        return amap_connector.verify()
    status = next((c for c in connector_statuses() if c["id"] == connector_id), None)
    if status:
        return status
    raise HTTPException(status_code=404, detail="连接器尚未实现真实授权流程")


def _serialize_memory_note(n: MemoryNoteRecord) -> dict[str, Any]:
    return {
        "id": n.id,
        "folder_id": n.folder_id,
        "folder_name": n.folder_name,
        "scope_lock": n.scope_lock,
        "tense": n.tense,
        "title": n.title,
        "content": n.content,
        "origin_hint": n.origin_hint or "记忆档案",
        "updated_at": n.updated_at.isoformat() if n.updated_at else None,
    }


def _serialize_chat_message(
    msg: ChatMessageRecord,
    media_by_id: dict[str, GeneratedMediaRecord],
) -> dict[str, Any]:
    badges: list[str] = []
    if msg.source_badges_json:
        try:
            parsed_b = json.loads(msg.source_badges_json)
            if isinstance(parsed_b, list):
                badges = [str(x) for x in parsed_b if x]
        except Exception:
            pass
    media_obj = media_by_id.get(msg.media_id) if msg.media_id else None
    trace_dict = None
    if msg.trace_json:
        try:
            trace_dict = json.loads(msg.trace_json)
        except Exception:
            trace_dict = None
    return {
        "id": msg.id,
        "session_id": msg.session_id,
        "is_user": msg.is_user,
        "text": msg.text,
        "tag": msg.tag,
        "rich_widget_type": msg.rich_widget_type,
        "quoted_text": msg.quoted_text,
        "quoted_emoji": msg.quoted_emoji,
        "reaction_emoji": msg.reaction_emoji,
        "is_proactive_push": msg.is_proactive_push,
        "feedback_state": msg.feedback_state,
        "source_badges": badges,
        "generated_media": media_record_to_schema(media_obj).model_dump() if media_obj else None,
        "trace": trace_dict,
        "created_at": msg.created_at.isoformat() if msg.created_at else None,
    }


@router.get("/bootstrap")
def bootstrap_state(session_id: str = "main", db: Session = Depends(get_db)) -> dict:
    """客户端冷启动/刷新页面时全量拉取用户画像、历史聊天记录、活跃记忆列表、门禁单、承诺账本、定时任务与影音库。"""
    profile = db.get(UserProfile, "default_user")
    if profile and profile.wiki_about:
        cleaned_wiki = sanitize_wiki_about(profile.wiki_about)
        if cleaned_wiki != profile.wiki_about:
            profile.wiki_about = cleaned_wiki
            db.commit()

    approvals = db.scalars(select(ApprovalRecord).order_by(ApprovalRecord.created_at.desc())).all()
    promises = db.scalars(select(PromiseRecord).order_by(PromiseRecord.created_at.desc())).all()
    tasks = db.scalars(select(ScheduledTaskRecord).order_by(ScheduledTaskRecord.created_at.desc())).all()
    for_you = db.scalars(select(ForYouRecord).order_by(ForYouRecord.sort_order.asc())).all()
    media = db.scalars(select(GeneratedMediaRecord).order_by(GeneratedMediaRecord.created_at.desc())).all()
    rules = db.scalars(select(RuleRecord).order_by(RuleRecord.id.desc())).all()
    notes = db.scalars(
        select(MemoryNoteRecord)
        .where(MemoryNoteRecord.tense != "过去")
        .order_by(MemoryNoteRecord.updated_at.desc())
    ).all()
    recent_chat_desc = db.scalars(
        select(ChatMessageRecord)
        .where(ChatMessageRecord.session_id == session_id)
        .order_by(ChatMessageRecord.id.desc())
        .limit(80)
    ).all()
    chat_rows = list(reversed(recent_chat_desc))
    media_map = {m.id: m for m in media}

    return {
        "status": "ok",
        "integrations": integrations_catalog(),
        "backend_engine": "FastAPI + LangGraph 3.0 + Seedance 2.5",
        "profile": {
            "agent_name": profile.agent_name if profile else "小同",
            "user_name": profile.user_name if profile else "小周",
            "preferred_title": profile.preferred_title if profile else "小周",
            "wiki_about": profile.wiki_about if profile else "",
            "thinking_mode": profile.thinking_mode if profile else "balanced",
            "intimacy_score": profile.intimacy_score if profile else 820,
            "invite_code": profile.invite_code if profile else "XT-2400-ZHOU",
            "bonus_quota_earned": profile.bonus_quota_earned if profile else 2400,
            "morning_brief_schedule": profile.morning_brief_schedule if profile else "每天 08:15",
            "evening_brief_schedule": profile.evening_brief_schedule if profile else "每天 22:20",
        },
        "approvals": [
            {
                "id": a.id,
                "title": a.title,
                "source": a.source,
                "gate_tag": a.gate_tag,
                "draft_preview": a.draft_preview,
                "resolved": a.resolved,
                "resolution_text": a.resolution_text,
            }
            for a in approvals
        ],
        "promises": [
            {
                "id": p.id,
                "title": p.title,
                "subtitle": p.subtitle,
                "is_mine": p.is_mine,
                "draft_text": p.draft_text,
                "done": p.done,
            }
            for p in promises
        ],
        "scheduled_tasks": [
            {
                "id": t.id,
                "title": t.title,
                "schedule_cron": t.schedule_cron,
                "fire_date": t.fire_date,
                "fire_hour": t.fire_hour,
                "fire_minute": t.fire_minute,
                "repeat_rule": t.repeat_rule,
                "is_alarm": t.is_alarm,
                "status_badge": t.status_badge,
                "active": t.active,
            }
            for t in tasks
        ],
        "for_you_feed": [
            {
                "id": f.id,
                "emoji": f.emoji,
                "title": f.title,
                "time_ago": f.time_ago,
                "body": f.body,
                "inline_tags": [x for x in f.inline_tags_csv.split(",") if x],
                "illustration_pose": f.illustration_pose,
                "cta_label": f.cta_label,
                "cta_draft_prompt": f.cta_draft_prompt,
                "feedback_state": f.feedback_state,
            }
            for f in for_you
        ],
        "generated_media": [media_record_to_schema(m).model_dump() for m in media],
        "memory_notes": [_serialize_memory_note(n) for n in notes],
        "chat_messages": [_serialize_chat_message(c, media_map) for c in chat_rows],
        "rules_count": len(rules),
        "memory_notes_count": len(notes),
    }


@router.post("/chat/turn", response_model=ChatTurnResponse)
def chat_turn(req: ChatTurnRequest, db: Session = Depends(get_db)) -> ChatTurnResponse:
    """主对话与无痕旁聊统一入口：执行 LangGraph 五维输入 -> Tool Calling -> 四维输出并持久化 Checkpoint。"""
    if req.is_side_chat or req.session_id == 'side':
        raise HTTPException(409, '请升级客户端，使用隔离的临时聊天入口。')
    return run_samesoul_langgraph_turn(db=db, req=req)


@router.post("/chat/stream")
def chat_stream(req: ChatTurnRequest, db: Session = Depends(get_db)) -> StreamingResponse:
    """SSE 逐字流式输出入口：实时推送 lead_bubble / stage / tool / token / done 事件与持久化 checkpoint_id。"""
    if req.is_side_chat or req.session_id == 'side':
        raise HTTPException(409, '请升级客户端，使用隔离的临时聊天入口。')
    return StreamingResponse(
        stream_samesoul_langgraph_turn(db=db, req=req),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


# ==================== Seedance 2.5 / 2.0 异步全模态视频生成接口 ====================


@router.post("/videos/tasks", response_model=VideoTaskResponseSchema)
def create_video_generation_task(
    req: VideoTaskCreateRequest,
    db: Session = Depends(get_db),
) -> VideoTaskResponseSchema:
    """
    创建火山方舟 Seedance 2.5 / 2.0 视频生成任务：
    支持文生视频、首帧/首尾帧图生视频、全模态参考 (`reference`)、视频编辑 (`edit`)、视频延长 (`extend`) 与 480p 样片 (`draft`)。
    """
    try:
        preset = match_media_preset(req.prompt or "大女主", is_video=True)
        task_rec, _ = submit_seedance_video_task(
            db=db,
            session_id=req.session_id,
            prompt=req.prompt,
            art_preset=preset,
            requested_model=req.model,
            first_frame_url=req.first_frame_url,
            last_frame_url=req.last_frame_url,
            reference_images=req.reference_images,
            reference_videos=req.reference_videos,
            reference_audios=req.reference_audios,
            draft_task_id=req.draft_task_id,
            omni_reference_task_type=req.omni_reference_task_type,
            resolution=req.resolution,
            ratio=req.ratio,
            duration=req.duration,
            generate_audio=req.generate_audio,
            watermark=req.watermark,
            output_format=req.output_format,
            return_last_frame=req.return_last_frame,
            draft=req.draft,
            enable_web_search=req.enable_web_search,
            priority=req.priority,
        )
        return task_record_to_schema(task_rec)
    except SeedanceValidationError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc


@router.get("/videos/tasks", response_model=list[VideoTaskResponseSchema])
def list_video_generation_tasks(limit: int = 20, db: Session = Depends(get_db)) -> list[VideoTaskResponseSchema]:
    rows = db.scalars(
        select(VideoGenerationTaskRecord).order_by(VideoGenerationTaskRecord.created_at.desc()).limit(limit)
    ).all()
    return [task_record_to_schema(r) for r in rows]


@router.get("/videos/tasks/{task_id}", response_model=VideoTaskResponseSchema)
def get_video_generation_task(task_id: str, db: Session = Depends(get_db)) -> VideoTaskResponseSchema:
    """查询指定视频生成任务最新状态（若处于 queued/running 则实时同步方舟进度并自动落盘 MP4）。"""
    rec = refresh_seedance_task_once(db=db, task_id_or_ark_id=task_id)
    if rec is None:
        raise HTTPException(status_code=404, detail=f"Video task {task_id} not found")
    return task_record_to_schema(rec)


@router.post("/videos/tasks/{task_id}/promote-draft", response_model=VideoTaskResponseSchema)
def promote_draft_video_task(
    task_id: str,
    req: VideoTaskPromoteDraftRequest,
    db: Session = Depends(get_db),
) -> VideoTaskResponseSchema:
    """基于已成功的 480p Draft 样片任务 ID（有效期 14 天）一键生成 720p/1080p 高清正式视频。"""
    source = refresh_seedance_task_once(db=db, task_id_or_ark_id=task_id)
    if source is None:
        raise HTTPException(status_code=404, detail=f"Source draft task {task_id} not found")
    if not source.ark_task_id:
        raise HTTPException(status_code=400, detail="该样片缺少有效的火山方舟任务 ID (ark_task_id)")
    if source.status != "succeeded":
        raise HTTPException(status_code=400, detail=f"需等待样片生成成功后再转正式片（当前状态：{source.status}）")

    try:
        preset = match_media_preset(source.prompt, is_video=True)
        promoted, _ = submit_seedance_video_task(
            db=db,
            session_id=source.session_id,
            prompt=f"{source.prompt}（正式高清版）",
            art_preset=preset,
            requested_model=source.model,
            draft_task_id=source.ark_task_id,
            resolution=req.resolution,
            output_format=req.output_format,
            watermark=req.watermark,
            draft=False,
        )
        return task_record_to_schema(promoted)
    except SeedanceValidationError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc


@router.post("/videos/tasks/{task_id}/cancel")
def cancel_video_generation_task(task_id: str, db: Session = Depends(get_db)) -> dict[str, Any]:
    try:
        task, cancelled, message = cancel_seedance_video_task(db, task_id)
        return {"task": task_record_to_schema(task).model_dump(), "cancelled": cancelled, "message": message}
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    except VideoTaskCancellationError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc


@router.post("/webhooks/ark/seedance")
def ark_seedance_webhook(payload: dict[str, Any], db: Session = Depends(get_db)) -> dict[str, Any]:
    """接收火山方舟 `callback_url` 推送的状态变更通知（5 秒内快速幂等响应）。"""
    matched = apply_ark_webhook_payload(db=db, payload=payload)
    return {"received": True, "matched": matched}


@router.get("/checkpoints/{session_id}")
def get_session_checkpoints(session_id: str, limit: int = 10) -> dict:
    """查看指定会话 thread_id 已持久化落库的 LangGraph Checkpoint 历史（支持断点回溯与审计）。"""
    _, backend_name = get_checkpointer()
    items = list_thread_checkpoints(thread_id=session_id, limit=limit)
    return {
        "thread_id": session_id,
        "checkpointer_backend": backend_name,
        "count": len(items),
        "checkpoints": items,
    }


@router.post("/approvals/{approval_id}/resolve")
def resolve_approval(
    approval_id: str,
    req: ApprovalResolveRequest,
    db: Session = Depends(get_db),
) -> dict:
    item = db.get(ApprovalRecord, approval_id)
    if item is None:
        raise HTTPException(status_code=404, detail="Approval item not found")
    item.resolved = True
    item.resolution_text = req.note or ("用户已确认放行并执行完毕" if req.approved else "用户已拒绝本次对外动作")
    db.commit()
    return {"id": item.id, "resolved": item.resolved, "resolution_text": item.resolution_text}


@router.get("/memory/notes")
def list_active_memory_notes(db: Session = Depends(get_db)) -> dict:
    """拉取全部活跃记忆条目（供前端对话后无感刷新记忆文件夹）。"""
    notes = db.scalars(
        select(MemoryNoteRecord)
        .where(MemoryNoteRecord.tense != "过去")
        .order_by(MemoryNoteRecord.updated_at.desc())
    ).all()
    profile = db.get(UserProfile, "default_user")
    return {
        "wiki_about": profile.wiki_about if profile else "",
        "memory_notes": [_serialize_memory_note(n) for n in notes],
    }


@router.post("/memory/notes")
def create_memory_note(req: MemoryNoteCreateRequest, db: Session = Depends(get_db)) -> dict:
    note, created_new = upsert_deduplicated_memory_note(
        db=db,
        folder_id=req.folder_id,
        folder_name=req.folder_name,
        scope_lock=req.scope_lock,
        tense=req.tense,
        title=req.title,
        content=req.content,
        origin_hint="客户端手动共编录入",
    )
    return {
        **_serialize_memory_note(note),
        "deduplicated": not created_new,
    }


@router.patch("/memory/notes/{note_id}")
@router.post("/memory/notes/{note_id}/update")
def update_memory_note_endpoint(
    note_id: str,
    req: MemoryNoteUpdateRequest,
    db: Session = Depends(get_db),
) -> dict:
    note = db.get(MemoryNoteRecord, note_id)
    if note is None:
        raise HTTPException(status_code=404, detail="Memory note not found")
    if req.title is not None and req.title.strip():
        note.title = req.title.strip()
    if req.content is not None and req.content.strip():
        note.content = req.content.strip()
    if req.tense is not None and req.tense.strip():
        note.tense = req.tense.strip()
    vecs = compute_embeddings_batch([f"{note.title} {note.content}"])
    if vecs:
        note.embedding_json = json.dumps(vecs[0])
    db.commit()
    return _serialize_memory_note(note)


@router.delete("/memory/notes/{note_id}")
@router.post("/memory/notes/{note_id}/delete")
def delete_memory_note_endpoint(note_id: str, db: Session = Depends(get_db)) -> dict:
    """将删除的记忆归档为「过去」时态，刷新页面不再出现且 RAG 永久过滤。"""
    note = db.get(MemoryNoteRecord, note_id)
    if note is None:
        return {"id": note_id, "archived": False}
    note.tense = "过去"
    note.scope_lock = "🔒 已归档历史"
    db.commit()
    return {"id": note.id, "archived": True}


@router.delete("/chat/messages")
@router.post("/chat/messages/clear")
def clear_session_chat_messages(session_id: str = "main", db: Session = Depends(get_db)) -> dict:
    res = db.execute(delete(ChatMessageRecord).where(ChatMessageRecord.session_id == session_id))
    db.commit()
    return {"session_id": session_id, "deleted": res.rowcount or 0}


@router.post("/for-you/{item_id}/feedback")
def for_you_feedback(
    item_id: str,
    req: ForYouFeedbackRequest,
    db: Session = Depends(get_db),
) -> dict:
    item = db.get(ForYouRecord, item_id)
    if item is None:
        raise HTTPException(status_code=404, detail="For-You item not found")
    item.feedback_state = "like" if req.is_like else "dislike"
    db.add(
        RuleRecord(
            title=f"{'多推荐' if req.is_like else '减少推荐'}：{item.title}",
            source="来自「猜你想要」点赞/点踩反馈",
            category="user" if req.is_like else "observing",
        )
    )
    db.commit()
    return {"id": item.id, "feedback_state": item.feedback_state}


@router.get("/calendar/samesoul.ics")
def get_samesoul_calendar_subscription_feed(db: Session = Depends(get_db)) -> Response:
    """提供标准 RFC 5545 iCalendar 订阅流（iPhone / Android 订阅 webcal:// 后自动同步所有手机提醒）。"""
    tasks = db.scalars(
        select(ScheduledTaskRecord)
        .where(ScheduledTaskRecord.active.is_(True))
        .order_by(ScheduledTaskRecord.created_at.desc())
    ).all()
    ics_text = build_calendar_feed_ics(list(tasks))
    return Response(
        content=ics_text.encode("utf-8"),
        media_type="text/calendar; charset=utf-8",
        headers={
            "Content-Disposition": 'inline; filename="samesoul.ics"',
            "Cache-Control": "no-cache, max-age=60",
        },
    )


@router.get("/reminders/{task_id}/calendar.ics")
def download_single_reminder_ics(
    task_id: str,
    title: str | None = None,
    fire_date: str | None = None,
    hour: int | None = None,
    minute: int | None = None,
    repeat_rule: str = "NONE",
    is_alarm: bool = True,
    db: Session = Depends(get_db),
) -> Response:
    """下载单条日程/闹钟标准 .ics 文件，iPhone Safari / Android 浏览器点开直接写入手机自带日历并设响铃提醒。"""
    rec = db.get(ScheduledTaskRecord, task_id)
    if rec is not None:
        ev_title = title or rec.title
        ev_date = fire_date or rec.fire_date or "2026-12-04"
        ev_hour = hour if hour is not None else (rec.fire_hour if rec.fire_hour is not None else 9)
        ev_min = minute if minute is not None else (rec.fire_minute if rec.fire_minute is not None else 0)
        ev_repeat = repeat_rule if repeat_rule != "NONE" else (rec.repeat_rule or "NONE")
        ev_alarm = rec.is_alarm if title is None else is_alarm
    else:
        ev_title = title or "Samesoul 手机提醒"
        ev_date = fire_date or "2026-12-04"
        ev_hour = hour if hour is not None else 9
        ev_min = minute if minute is not None else 0
        ev_repeat = repeat_rule
        ev_alarm = is_alarm

    ics_text = build_single_event_ics(
        task_id=task_id,
        title=ev_title,
        fire_date=ev_date,
        hour=ev_hour,
        minute=ev_min,
        repeat_rule=ev_repeat,
        is_alarm=ev_alarm,
    )
    return Response(
        content=ics_text.encode("utf-8"),
        media_type="text/calendar; charset=utf-8",
        headers={
            "Content-Disposition": f'attachment; filename="samesoul_{task_id}.ics"',
            "Cache-Control": "no-cache",
        },
    )


@router.patch("/settings/profile")
def update_profile(req: ProfileUpdateRequest, db: Session = Depends(get_db)) -> dict:
    profile = db.get(UserProfile, "default_user")
    if profile is None:
        profile = UserProfile(id="default_user")
        db.add(profile)
    for field in (
        "agent_name",
        "preferred_title",
        "wiki_about",
        "thinking_mode",
        "morning_brief_schedule",
        "evening_brief_schedule",
    ):
        val = getattr(req, field)
        if val is not None:
            setattr(profile, field, val)
    db.commit()
    return {
        "agent_name": profile.agent_name,
        "preferred_title": profile.preferred_title,
        "thinking_mode": profile.thinking_mode,
    }
