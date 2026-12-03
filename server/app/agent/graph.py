from collections.abc import Iterator
import json
from typing import Any, TypedDict
import httpx
from langgraph.graph import END, START, StateGraph
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.agent.checkpointer import get_checkpointer
from app.agent.smart_planner import plan_local_agent_turn
from app.agent.tools import build_openai_tool_schemas, execute_tool_with_scope_lock
from app.core.config import settings
from app.models.entities import ChatMessageRecord, UserProfile
from app.schemas.api_schemas import (
    AgentTurnTraceSchema,
    ChatTurnRequest,
    ChatTurnResponse,
    GeneratedMediaSchema,
    ToolCallLogSchema,
)
from app.services.memory_rag import load_active_preference_memory, retrieve_scope_locked_context


class AgentGraphState(TypedDict, total=False):
    # 全程使用纯 JSON/MsgPack 可序列化结构，确保 PostgresSaver / SqliteSaver 100% 持久化落库
    session_id: str
    user_text: str
    is_side_chat: bool
    quoted_title: str | None
    quoted_emoji: str | None
    quoted_context: str | None
    llm_base_url: str
    llm_model: str
    llm_api_key: str

    # 5 维输入产物
    history_messages: list[dict[str, Any]]
    history_preview: list[str]
    injected_tools: list[str]
    recalled_context: list[str]
    preference_memory: list[str]
    openai_messages: list[dict[str, Any]]
    openai_tools: list[dict[str, Any]]
    payload_preview: str

    # 推理与工具调用中间态
    engine_mode: str
    planned_tool_calls: list[dict[str, Any]]
    draft_reply: str
    follow_up_bubble: str | None
    user_reaction_emoji: str | None
    suggestions: list[str]

    # 4 维输出产物（字典形态，支持 Checkpoint 无损恢复）
    tool_logs_raw: list[dict[str, Any]]
    rich_widget_type: str | None
    action_label: str | None
    action_route: str | None
    task_result_summary: str | None
    generated_media_raw: dict[str, Any] | None
    updated_preferred_title: str | None
    state_deltas: dict[str, Any]
    final_response_raw: dict[str, Any]


def _chunk_text_for_sse(text: str, chunk_size: int = 4) -> list[str]:
    if not text:
        return []
    return [text[i : i + chunk_size] for i in range(0, len(text), chunk_size)]


def _build_compiled_graph(db: Session, profile: UserProfile):
    saver, ckpt_backend_name = get_checkpointer()

    def assemble_5_inputs(state: AgentGraphState) -> AgentGraphState:
        recent_rows = list(
            reversed(
                db.scalars(
                    select(ChatMessageRecord)
                    .where(ChatMessageRecord.session_id == state["session_id"])
                    .order_by(ChatMessageRecord.id.desc())
                    .limit(8)
                ).all()
            )
        )
        history_msgs = [
            {"role": "user" if r.is_user else "assistant", "content": r.text}
            for r in recent_rows
            if r.text.strip()
        ]
        history_preview = [
            f"{'User' if m['role'] == 'user' else profile.agent_name}: {m['content'][:52]}"
            for m in history_msgs
        ]
        injected_tools = [
            *([] if state["is_side_chat"] else ["update_memory_preference（读写称呼与偏好 · 🔒 个人档案）"]),
            *([] if state["is_side_chat"] else ["update_for_you_feed（更新「猜你想要」推荐流）"]),
            "create_scheduled_task（定时推送与云端盯盘 · 🔒 任务与定时）",
            "create_sentinel_approval（对外动作预审 · 🔒 Sentinel 门禁）",
            "plan_multi_route_map（全国多地区行程地图与景点团购）",
            "run_cloud_pc_task（Linux 2vCPU/4GB 云电脑）",
            "generate_image（AI 多风格图像生成 · 归档影音库）",
            "generate_video（AI 动态短视频生成 · 归档影音库）",
        ]
        recalled = retrieve_scope_locked_context(
            db=db,
            query=state["user_text"],
            recent_texts=[m["content"] for m in history_msgs],
            quoted_context=state.get("quoted_context"),
            profile=profile,
        )
        pref_mem = load_active_preference_memory(db, profile, state["is_side_chat"])
        openai_tools = build_openai_tool_schemas(state["is_side_chat"])

        sys_prompt = (
            f"你是用户的个人 AI 伙伴「{profile.agent_name}」（Samesoul 3.0 LangGraph 生产后端）。\n"
            f"【偏好记忆】\n" + "\n".join(f"- {x}" for x in pref_mem) + "\n"
            f"【范围锁召回上下文】\n" + "\n".join(f"- {x}" for x in recalled) + "\n"
            f"请自然称呼用户为「{profile.preferred_title}」，对外发消息/打电话/买票前必须调用 create_sentinel_approval。"
        )
        openai_messages = [
            {"role": "system", "content": sys_prompt},
            *history_msgs,
            {"role": "user", "content": state["user_text"]},
        ]
        payload_preview = json.dumps(
            {
                "model": state["llm_model"],
                "thread_id": state["session_id"],
                "checkpointer": ckpt_backend_name,
                "messages": openai_messages,
                "tools": openai_tools,
                "tool_choice": "auto",
            },
            ensure_ascii=False,
            indent=2,
        )
        return {
            "history_messages": history_msgs,
            "history_preview": history_preview,
            "injected_tools": injected_tools,
            "recalled_context": recalled,
            "preference_memory": pref_mem,
            "openai_messages": openai_messages,
            "openai_tools": openai_tools,
            "payload_preview": payload_preview,
            "tool_logs_raw": [],
            "rich_widget_type": None,
            "action_label": None,
            "action_route": None,
            "task_result_summary": None,
            "generated_media_raw": None,
            "updated_preferred_title": None,
            "follow_up_bubble": None,
            "user_reaction_emoji": None,
            "state_deltas": {},
        }

    def agent_reason(state: AgentGraphState) -> AgentGraphState:
        clean = state["user_text"].strip()
        if clean.startswith("【引用卡片：") and "】\n" in clean:
            clean = clean.split("】\n", 1)[1].strip()
        title = profile.preferred_title
        history_msgs = state.get("history_messages", [])

        api_key = (state.get("llm_api_key") or "").strip()
        if api_key:
            try:
                with httpx.Client(timeout=28.0) as client:
                    resp = client.post(
                        state["llm_base_url"],
                        headers={
                            "Content-Type": "application/json",
                            "Authorization": f"Bearer {api_key}",
                        },
                        json={
                            "model": state["llm_model"],
                            "messages": state["openai_messages"],
                            "tools": state["openai_tools"],
                            "tool_choice": "auto",
                            "temperature": 0.5,
                        },
                    )
                    resp.raise_for_status()
                    data = resp.json()
                    msg = data["choices"][0]["message"]
                    raw_tcs = msg.get("tool_calls") or []
                    planned: list[dict[str, Any]] = []
                    for tc in raw_tcs:
                        fn = tc.get("function", {})
                        try:
                            fn_args = json.loads(fn.get("arguments") or "{}")
                        except json.JSONDecodeError:
                            fn_args = {}
                        planned.append({"name": fn.get("name", ""), "args": fn_args, "id": tc.get("id", "call_1")})
                    return {
                        "engine_mode": f"LangGraph + 云端实时模型 ({state['llm_model']})",
                        "planned_tool_calls": planned,
                        "draft_reply": (msg.get("content") or "").strip(),
                        "suggestions": [],
                    }
            except Exception:
                pass

        return plan_local_agent_turn(
            clean_input=clean,
            quoted_title=state.get("quoted_title"),
            is_side_chat=state["is_side_chat"],
            history_msgs=history_msgs,
            recalled_context=state.get("recalled_context", []),
            injected_tools=state.get("injected_tools", []),
            profile=profile,
            ckpt_backend_name=ckpt_backend_name,
        )

    def execute_tools_node(state: AgentGraphState) -> AgentGraphState:
        logs_raw: list[dict[str, Any]] = []
        rich_type = None
        act_label = None
        act_route = None
        task_summary = None
        gen_media_raw = None
        updated_title = None
        deltas: dict[str, Any] = {}

        for tc in state.get("planned_tool_calls", []):
            res = execute_tool_with_scope_lock(
                db=db,
                profile=profile,
                tool_name=tc["name"],
                args=tc.get("args", {}),
                is_side_chat=state["is_side_chat"],
            )
            log_obj: ToolCallLogSchema = res["log"]
            logs_raw.append(log_obj.model_dump())
            rich_type = rich_type or res.get("rich_widget_type")
            act_label = act_label or res.get("action_label")
            act_route = act_route or res.get("action_route")
            task_summary = task_summary or res.get("task_result_summary")
            if res.get("generated_media") is not None and gen_media_raw is None:
                gm: GeneratedMediaSchema = res["generated_media"]
                gen_media_raw = gm.model_dump()
            updated_title = updated_title or res.get("updated_preferred_title")
            if res.get("state_delta"):
                deltas.update(res["state_delta"])

        return {
            "tool_logs_raw": logs_raw,
            "rich_widget_type": rich_type,
            "action_label": act_label,
            "action_route": act_route,
            "task_result_summary": task_summary,
            "generated_media_raw": gen_media_raw,
            "updated_preferred_title": updated_title,
            "state_deltas": deltas,
        }

    def synthesize_4_outputs(state: AgentGraphState) -> AgentGraphState:
        logs_raw = state.get("tool_logs_raw", [])
        logs = [ToolCallLogSchema.model_validate(x) for x in logs_raw]
        gen_media = (
            GeneratedMediaSchema.model_validate(state["generated_media_raw"])
            if state.get("generated_media_raw")
            else None
        )
        trace = AgentTurnTraceSchema(
            engine_mode=state.get("engine_mode", "LangGraph StateGraph"),
            checkpointer_backend=ckpt_backend_name,
            user_instruction=state["user_text"],
            history_turn_count=len(state.get("history_preview", [])),
            history_preview=state.get("history_preview", []),
            injected_tools=state.get("injected_tools", []),
            recalled_context_items=state.get("recalled_context", []),
            active_preference_memory=state.get("preference_memory", []),
            tool_calls=logs,
            task_result_summary=state.get("task_result_summary"),
            follow_up_suggestions=state.get("suggestions", []),
            assembled_payload_preview=state.get("payload_preview", "{}"),
        )
        tag = state.get("task_result_summary") or "LangGraph 推理完成"
        final_reply = (state.get("draft_reply") or "").strip()
        api_key = (state.get("llm_api_key") or "").strip()
        if not final_reply and logs and api_key:
            try:
                tool_summary_text = "\n".join(f"- {lg.tool_name}: {lg.result_summary}" for lg in logs)
                followup_msgs = [
                    *state.get("openai_messages", []),
                    {
                        "role": "system",
                        "content": f"工具已执行完毕，结果如下：\n{tool_summary_text}\n请直接向用户汇报执行结果与关键结论，不要反问是否需要执行。",
                    },
                ]
                with httpx.Client(timeout=24.0) as client:
                    r2 = client.post(
                        state["llm_base_url"],
                        headers={"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"},
                        json={"model": state["llm_model"], "messages": followup_msgs, "temperature": 0.4},
                    )
                    r2.raise_for_status()
                    final_reply = (r2.json()["choices"][0]["message"].get("content") or "").strip()
            except Exception:
                pass
        if not final_reply:
            final_reply = (
                f"{profile.preferred_title}，已为你执行完毕：" + "；".join(lg.result_summary for lg in logs)
                if logs
                else "已处理完毕。"
            )
        resp = ChatTurnResponse(
            reply_text=final_reply,
            tag=tag,
            trace=trace,
            rich_widget_type=state.get("rich_widget_type"),
            action_label=state.get("action_label"),
            action_route=state.get("action_route"),
            generated_media=gen_media,
            follow_up_bubble_text=state.get("follow_up_bubble"),
            user_reaction_emoji=state.get("user_reaction_emoji"),
            updated_preferred_title=state.get("updated_preferred_title"),
            state_deltas=state.get("state_deltas", {}),
        )

        db.add(
            ChatMessageRecord(
                session_id=state["session_id"],
                is_user=True,
                text=state["user_text"],
                quoted_text=state.get("quoted_title"),
                quoted_emoji=state.get("quoted_emoji"),
                reaction_emoji=state.get("user_reaction_emoji"),
            )
        )
        db.add(
            ChatMessageRecord(
                session_id=state["session_id"],
                is_user=False,
                text=resp.reply_text,
                tag=resp.tag,
                rich_widget_type=resp.rich_widget_type,
                media_id=resp.generated_media.id if resp.generated_media else None,
                trace_json=trace.model_dump_json(),
            )
        )
        profile.intimacy_score += 3
        db.commit()
        return {"final_response_raw": resp.model_dump()}

    def route_after_reason(state: AgentGraphState) -> str:
        return "execute_tools" if state.get("planned_tool_calls") else "synthesize_4_outputs"

    builder = StateGraph(AgentGraphState)
    builder.add_node("assemble_5_inputs", assemble_5_inputs)
    builder.add_node("agent_reason", agent_reason)
    builder.add_node("execute_tools", execute_tools_node)
    builder.add_node("synthesize_4_outputs", synthesize_4_outputs)

    builder.add_edge(START, "assemble_5_inputs")
    builder.add_edge("assemble_5_inputs", "agent_reason")
    builder.add_conditional_edges("agent_reason", route_after_reason)
    builder.add_edge("execute_tools", "synthesize_4_outputs")
    builder.add_edge("synthesize_4_outputs", END)

    compiled = builder.compile(checkpointer=saver)
    return compiled, ckpt_backend_name


def _make_initial_state(req: ChatTurnRequest) -> AgentGraphState:
    return {
        "session_id": req.session_id,
        "user_text": req.user_text,
        "is_side_chat": req.is_side_chat,
        "quoted_title": req.quoted_title,
        "quoted_emoji": req.quoted_emoji,
        "quoted_context": req.quoted_context,
        "llm_base_url": req.llm_base_url or settings.llm_base_url,
        "llm_model": req.llm_model or settings.llm_model,
        "llm_api_key": req.llm_api_key if req.llm_api_key is not None else settings.llm_api_key,
    }


def run_samesoul_langgraph_turn(db: Session, req: ChatTurnRequest) -> ChatTurnResponse:
    """同步调用 LangGraph 并自动落库持久化 Checkpoint。"""
    profile = db.get(UserProfile, "default_user")
    if profile is None:
        profile = UserProfile(id="default_user")
        db.add(profile)
        db.commit()

    compiled, ckpt_backend_name = _build_compiled_graph(db, profile)
    cfg = {"configurable": {"thread_id": req.session_id}}
    final_state = compiled.invoke(_make_initial_state(req), config=cfg)

    snapshot = compiled.get_state(cfg)
    ckpt_id = snapshot.config.get("configurable", {}).get("checkpoint_id")

    resp = ChatTurnResponse.model_validate(final_state["final_response_raw"])
    resp.trace.checkpoint_id = ckpt_id
    resp.trace.checkpointer_backend = ckpt_backend_name
    return resp


def stream_samesoul_langgraph_turn(db: Session, req: ChatTurnRequest) -> Iterator[str]:
    """
    真实 SSE (Server-Sent Events) 逐字流式生成器：
    按 LangGraph 节点实时推送 `stage` -> `tool` -> `token`（逐字吐字）-> `done`（含持久化 checkpoint_id）。
    """
    profile = db.get(UserProfile, "default_user")
    if profile is None:
        profile = UserProfile(id="default_user")
        db.add(profile)
        db.commit()

    compiled, ckpt_backend_name = _build_compiled_graph(db, profile)
    cfg = {"configurable": {"thread_id": req.session_id}}

    final_resp_dict: dict[str, Any] | None = None

    for update in compiled.stream(_make_initial_state(req), config=cfg, stream_mode="updates"):
        for node_name, node_payload in update.items():
            if node_name == "assemble_5_inputs":
                yield "event: stage\ndata: " + json.dumps(
                    {
                        "node": "assemble_5_inputs",
                        "label": f"已组装 5 维输入（召回 {len(node_payload.get('recalled_context', []))} 项上下文）",
                    },
                    ensure_ascii=False,
                ) + "\n\n"
            elif node_name == "agent_reason":
                planned = node_payload.get("planned_tool_calls", [])
                yield "event: stage\ndata: " + json.dumps(
                    {
                        "node": "agent_reason",
                        "label": f"已完成推理规划（拟执行 {len(planned)} 项工具）",
                    },
                    ensure_ascii=False,
                ) + "\n\n"
            elif node_name == "execute_tools":
                for log_item in node_payload.get("tool_logs_raw", []):
                    yield "event: tool\ndata: " + json.dumps(log_item, ensure_ascii=False) + "\n\n"
            elif node_name == "synthesize_4_outputs":
                final_resp_dict = node_payload.get("final_response_raw")
                if final_resp_dict:
                    reply_text = str(final_resp_dict.get("reply_text", ""))
                    for piece in _chunk_text_for_sse(reply_text, chunk_size=4):
                        yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"

    snapshot = compiled.get_state(cfg)
    ckpt_id = snapshot.config.get("configurable", {}).get("checkpoint_id")

    if final_resp_dict is not None:
        resp = ChatTurnResponse.model_validate(final_resp_dict)
        resp.trace.checkpoint_id = ckpt_id
        resp.trace.checkpointer_backend = ckpt_backend_name
        yield "event: done\ndata: " + resp.model_dump_json() + "\n\n"
