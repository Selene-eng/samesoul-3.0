import time
from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import StreamingResponse
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.agent.checkpointer import get_checkpointer, list_thread_checkpoints
from app.agent.graph import run_samesoul_langgraph_turn, stream_samesoul_langgraph_turn
from app.core.database import get_db
from app.models.entities import (
    ApprovalRecord,
    ForYouRecord,
    GeneratedMediaRecord,
    MemoryNoteRecord,
    PromiseRecord,
    RuleRecord,
    ScheduledTaskRecord,
    UserProfile,
)
from app.schemas.api_schemas import (
    ApprovalResolveRequest,
    ChatTurnRequest,
    ChatTurnResponse,
    ForYouFeedbackRequest,
    MemoryNoteCreateRequest,
    ProfileUpdateRequest,
)

router = APIRouter(prefix="/v1", tags=["samesoul3"])


@router.get("/bootstrap")
def bootstrap_state(db: Session = Depends(get_db)) -> dict:
    """客户端冷启动一次拉取用户画像、门禁单、承诺账本、定时任务、猜你想要与影音内容库。"""
    profile = db.get(UserProfile, "default_user")
    approvals = db.scalars(select(ApprovalRecord).order_by(ApprovalRecord.created_at.desc())).all()
    promises = db.scalars(select(PromiseRecord).order_by(PromiseRecord.created_at.desc())).all()
    tasks = db.scalars(select(ScheduledTaskRecord).order_by(ScheduledTaskRecord.created_at.desc())).all()
    for_you = db.scalars(select(ForYouRecord).order_by(ForYouRecord.sort_order.asc())).all()
    media = db.scalars(select(GeneratedMediaRecord).order_by(GeneratedMediaRecord.created_at.desc())).all()
    rules = db.scalars(select(RuleRecord).order_by(RuleRecord.id.desc())).all()
    notes = db.scalars(select(MemoryNoteRecord).where(MemoryNoteRecord.tense != "过去")).all()

    return {
        "status": "ok",
        "backend_engine": "FastAPI + LangGraph 3.0",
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
        "generated_media": [
            {
                "id": m.id,
                "is_video": m.is_video,
                "title": m.title,
                "prompt": m.prompt,
                "art_preset": m.art_preset,
                "created_time": m.created_label,
                "duration_seconds": m.duration_seconds,
                "network_url": m.network_url,
            }
            for m in media
        ],
        "rules_count": len(rules),
        "memory_notes_count": len(notes),
    }


@router.post("/chat/turn", response_model=ChatTurnResponse)
def chat_turn(req: ChatTurnRequest, db: Session = Depends(get_db)) -> ChatTurnResponse:
    """主对话与无痕旁聊统一入口：执行 LangGraph 五维输入 -> Tool Calling -> 四维输出并持久化 Checkpoint。"""
    return run_samesoul_langgraph_turn(db=db, req=req)


@router.post("/chat/stream")
def chat_stream(req: ChatTurnRequest, db: Session = Depends(get_db)) -> StreamingResponse:
    """SSE 逐字流式输出入口：实时推送 stage / tool / token / done 事件与持久化 checkpoint_id。"""
    return StreamingResponse(
        stream_samesoul_langgraph_turn(db=db, req=req),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )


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


@router.post("/memory/notes")
def create_memory_note(req: MemoryNoteCreateRequest, db: Session = Depends(get_db)) -> dict:
    note = MemoryNoteRecord(
        id=f"mn_{int(time.time() * 1000)}",
        folder_id=req.folder_id,
        folder_name=req.folder_name,
        scope_lock=req.scope_lock,
        tense=req.tense,
        title=req.title,
        content=req.content,
        origin_hint="客户端手动共编录入",
    )
    db.add(note)
    db.commit()
    return {"id": note.id, "title": note.title, "scope_lock": note.scope_lock}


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
