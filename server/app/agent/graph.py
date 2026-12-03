from collections.abc import Iterator
import json
import re
from typing import Any, TypedDict
import httpx
from langgraph.graph import END, START, StateGraph
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.agent.checkpointer import get_checkpointer
from app.agent.smart_planner import match_deterministic_action_turn, plan_local_agent_turn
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
from app.services.live_weather import fetch_live_weather_report, is_weather_query
from app.services.memory_rag import load_active_preference_memory, retrieve_scope_locked_context


class AgentGraphState(TypedDict, total=False):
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
    defer_live_ollama_stream: bool
    planned_tool_calls: list[dict[str, Any]]
    draft_reply: str
    lead_bubble: str | None
    source_badges: list[str]
    follow_up_bubble: str | None
    user_reaction_emoji: str | None
    suggestions: list[str]

    # 4 维输出产物
    tool_logs_raw: list[dict[str, Any]]
    rich_widget_type: str | None
    action_label: str | None
    action_route: str | None
    task_result_summary: str | None
    generated_media_raw: dict[str, Any] | None
    updated_preferred_title: str | None
    state_deltas: dict[str, Any]
    final_response_raw: dict[str, Any]


def _strip_think_tags(text: str) -> str:
    cleaned = re.sub(r"<think>.*?</think>", "", text, flags=re.DOTALL)
    return cleaned.strip()


def _chunk_text_for_sse(text: str, chunk_size: int = 4) -> list[str]:
    if not text:
        return []
    return [text[i : i + chunk_size] for i in range(0, len(text), chunk_size)]


def _build_assistant_system_prompt(
    profile: UserProfile,
    pref_mem: list[str],
    recalled: list[str],
    extra_live_facts: str | None = None,
) -> str:
    base = (
        f"你是用户的贴心主动型个人 AI 助理「{profile.agent_name}」。\n"
        f"用户偏好的专属称呼是「{profile.preferred_title}」（自然对话时可适度使用或直接作答，不必每句生硬堆砌称呼）。\n"
        "【核心交互准则——必须严格遵守】\n"
        "1. 回复必须像真人助理（参考小豆/豆包风格）：直接、自然、口语化、干练准确，常规问答控制在 2～4 句话内讲清核心信息。\n"
        "2. 严禁自称“我是人工智能/大语言模型”，严禁说“我无法联网、无法查天气、无法订票或连接售票平台”！在 Samesoul 系统内你拥有实时查天气、查可选航班/车次/门票与票价、24h 云电脑比价、设提醒闹钟、代打电话（经 Sentinel 门禁确认）的完整能力。\n"
        "3. 当用户提出缺关键要素的办事需求（如「订个票」「订机票」「帮我订餐厅」）：不要列 1/2/3 长篇教程，直接用两三句话简明确认核心信息（例如问清是机票、火车票、景区门票还是演出票，以及出发地、目的地、日期和出行人数，告诉用户“我先帮你查可选班次和票价”）。\n"
        "4. 回答普通知识、日常建议、算术、翻译、写文案或闲聊时，直接给出准确答案，绝不套用“核心判断”“立即可走的第一步”等生硬模板，少用多余星号列表。\n"
        f"【用户偏好记忆】\n" + "\n".join(f"- {x}" for x in pref_mem[:4]) + "\n"
        f"【关联上下文】\n" + "\n".join(f"- {x}" for x in recalled[:3])
    )
    if extra_live_facts:
        base += f"\n【刚刚实时检索到的权威外部数据（请严格以此为准作答）】\n{extra_live_facts}"
    return base


def _call_ollama_sync(messages: list[dict[str, Any]]) -> str | None:
    if not settings.ollama_enabled:
        return None
    url = f"{settings.ollama_base_url.rstrip('/')}/api/chat"
    try:
        with httpx.Client(timeout=22.0) as client:
            resp = client.post(
                url,
                json={
                    "model": settings.ollama_model,
                    "messages": messages,
                    "think": False,
                    "stream": False,
                    "options": {"temperature": 0.45, "num_predict": 320},
                },
            )
            resp.raise_for_status()
            content = (resp.json().get("message") or {}).get("content") or ""
            cleaned = _strip_think_tags(content)
            return cleaned if cleaned else None
    except Exception:
        return None


def _stream_ollama_tokens(messages: list[dict[str, Any]]) -> Iterator[str]:
    if not settings.ollama_enabled:
        return
    url = f"{settings.ollama_base_url.rstrip('/')}/api/chat"
    with httpx.Client(timeout=28.0) as client:
        with client.stream(
            "POST",
            url,
            json={
                "model": settings.ollama_model,
                "messages": messages,
                "think": False,
                "stream": True,
                "options": {"temperature": 0.45, "num_predict": 340},
            },
        ) as resp:
            resp.raise_for_status()
            in_think = False
            for line in resp.iter_lines():
                if not line:
                    continue
                data = json.loads(line)
                piece = (data.get("message") or {}).get("content") or ""
                if not piece:
                    continue
                if "<think>" in piece:
                    in_think = True
                    piece = piece.split("<think>", 1)[0]
                if in_think:
                    if "</think>" in piece:
                        in_think = False
                        piece = piece.split("</think>", 1)[1]
                    else:
                        continue
                if piece:
                    yield piece


def _parse_client_weather_or_fetch(
    clean_input: str,
    quoted_context: str | None,
    history_msgs: list[dict[str, Any]],
) -> dict[str, Any]:
    if quoted_context and "[LIVE_WEATHER_JSON]" in quoted_context:
        try:
            raw_json = quoted_context.split("[LIVE_WEATHER_JSON]", 1)[1].strip()
            parsed = json.loads(raw_json)
            if isinstance(parsed, dict) and parsed.get("summary_text"):
                return parsed
        except Exception:
            pass
    return fetch_live_weather_report(clean_input, history_msgs)


def _is_nuanced_weather_question(text: str) -> bool:
    return any(
        k in text
        for k in ("跑步", "洗车", "钓鱼", "露营", "逛街", "迪士尼", "爬山", "晾衣服", "晒被子", "感冒", "为什么")
    )


def _build_compiled_graph(db: Session, profile: UserProfile, allow_defer_stream: bool = False):
    saver, ckpt_backend_name = get_checkpointer()

    def assemble_5_inputs(state: AgentGraphState) -> AgentGraphState:
        recent_rows = list(
            reversed(
                db.scalars(
                    select(ChatMessageRecord)
                    .where(ChatMessageRecord.session_id == state["session_id"])
                    .order_by(ChatMessageRecord.id.desc())
                    .limit(10)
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
            "query_live_weather（全球城市实时气象与逐时降雨预报 · Open-Meteo）",
            *([] if state["is_side_chat"] else ["update_memory_preference（读写称呼与偏好 · 🔒 个人档案）"]),
            *([] if state["is_side_chat"] else ["update_for_you_feed（更新「猜你想要」推荐流）"]),
            "create_scheduled_task（定时推送与云端盯盘 · 🔒 任务与定时）",
            "create_sentinel_approval（对外动作预审 · 🔒 Sentinel 门禁）",
            "plan_multi_route_map（全国多地区行程地图与景点团购）",
            "run_cloud_pc_task（Linux 2vCPU/4GB 云电脑）",
            "generate_image（AI 多风格图像生成 · 归档影音库）",
            "generate_video（AI 动态短视频生成 · 归档影音库）",
        ]
        clean_q_ctx = state.get("quoted_context")
        if clean_q_ctx and "[LIVE_WEATHER_JSON]" in clean_q_ctx:
            clean_q_ctx = clean_q_ctx.split("[LIVE_WEATHER_JSON]", 1)[0].strip() or None

        recalled = retrieve_scope_locked_context(
            db=db,
            query=state["user_text"],
            recent_texts=[m["content"] for m in history_msgs],
            quoted_context=clean_q_ctx,
            profile=profile,
        )
        pref_mem = load_active_preference_memory(db, profile, state["is_side_chat"])
        openai_tools = build_openai_tool_schemas(state["is_side_chat"])

        clean_user = state["user_text"].strip()
        if clean_user.startswith("【引用卡片：") and "】\n" in clean_user:
            clean_user = clean_user.split("】\n", 1)[1].strip()

        sys_prompt = _build_assistant_system_prompt(profile, pref_mem, recalled)
        openai_messages = [
            {"role": "system", "content": sys_prompt},
            *history_msgs,
            {"role": "user", "content": clean_user},
        ]
        active_model_label = state["llm_model"] if (state.get("llm_api_key") or "").strip() else settings.ollama_model
        payload_preview = json.dumps(
            {
                "model": active_model_label,
                "thread_id": state["session_id"],
                "checkpointer": ckpt_backend_name,
                "messages": openai_messages,
                "tools": openai_tools,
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
            "defer_live_ollama_stream": False,
            "lead_bubble": None,
            "source_badges": [],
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
        history_msgs = state.get("history_messages", [])

        # 1) 实时天气检索优先（1:1 复刻「我来查一下XX今天的天气。」+ 真实温度降雨穿衣建议 + 灰底信源标签）
        if is_weather_query(clean, history_msgs):
            rep = _parse_client_weather_or_fetch(clean, state.get("quoted_context"), history_msgs)
            weather_reply = rep["summary_text"]
            if _is_nuanced_weather_question(clean):
                sys_w = _build_assistant_system_prompt(
                    profile,
                    state.get("preference_memory", []),
                    state.get("recalled_context", []),
                    extra_live_facts=f"{rep['summary_text']}（详细实况：{json.dumps(rep.get('raw_facts', {}), ensure_ascii=False)}）",
                )
                nuanced = _call_ollama_sync(
                    [
                        {"role": "system", "content": sys_w},
                        *history_msgs[-4:],
                        {"role": "user", "content": clean},
                    ]
                )
                if nuanced:
                    weather_reply = nuanced
            return {
                "engine_mode": "LangGraph + 实时气象检索 (Open-Meteo)",
                "planned_tool_calls": [
                    {"name": "query_live_weather", "args": {"city": rep["city"], "summary": rep["summary_text"]}}
                ],
                "lead_bubble": rep.get("lead_bubble"),
                "draft_reply": weather_reply,
                "source_badges": list(rep.get("sources") or ["天气二四网", "天气网"]),
                "suggestions": [],
            }

        # 2) 专属富组件 / 多模态生图生视频 / 记忆与门禁确定性动作
        det = match_deterministic_action_turn(
            clean_input=clean,
            quoted_title=state.get("quoted_title"),
            is_side_chat=state["is_side_chat"],
            history_msgs=history_msgs,
            recalled_context=state.get("recalled_context", []),
            injected_tools=state.get("injected_tools", []),
            profile=profile,
            ckpt_backend_name=ckpt_backend_name,
        )
        if det is not None:
            return det

        # 3) 云端大模型（若配置了 LLM_API_KEY 或 ARK_API_KEY，自动关闭慢思考以实现毫秒级首响）
        api_key = (state.get("llm_api_key") or settings.ark_api_key or "").strip()
        if api_key:
            try:
                req_json: dict[str, Any] = {
                    "model": state["llm_model"],
                    "messages": state["openai_messages"],
                    "tools": state["openai_tools"],
                    "tool_choice": "auto",
                    "temperature": 0.5,
                }
                is_volc = "volces.com" in state["llm_base_url"]
                if is_volc:
                    req_json["thinking"] = {"type": "disabled"}
                with httpx.Client(timeout=26.0, trust_env=not is_volc) as client:
                    resp = client.post(
                        state["llm_base_url"],
                        headers={
                            "Content-Type": "application/json",
                            "Authorization": f"Bearer {api_key}",
                        },
                        json=req_json,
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
                        "draft_reply": _strip_think_tags(msg.get("content") or ""),
                        "suggestions": [],
                    }
            except Exception:
                pass

        # 4) 本机真实大模型 Ollama (qwen3.8:latest)
        if settings.ollama_enabled:
            if allow_defer_stream:
                # 在 SSE 流式通道中延后到流式吐字阶段直接从 Ollama 实时逐 token 推送，首字延迟 < 0.5s
                return {
                    "engine_mode": f"LangGraph + 本地大模型 ({settings.ollama_model})",
                    "defer_live_ollama_stream": True,
                    "planned_tool_calls": [],
                    "draft_reply": "",
                    "suggestions": [],
                }
            ollama_reply = _call_ollama_sync(state.get("openai_messages", []))
            if ollama_reply:
                return {
                    "engine_mode": f"LangGraph + 本地大模型 ({settings.ollama_model})",
                    "planned_tool_calls": [],
                    "draft_reply": ollama_reply,
                    "suggestions": [],
                }

        # 5) 离线兜底（无网单测或模型未启动时）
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

        # 若非延后流式且仍为空，执行回退合成
        if not state.get("defer_live_ollama_stream") and not final_reply:
            api_key = (state.get("llm_api_key") or settings.ark_api_key or "").strip()
            if logs and api_key:
                try:
                    tool_summary_text = "\n".join(f"- {lg.tool_name}: {lg.result_summary}" for lg in logs)
                    followup_msgs = [
                        *state.get("openai_messages", []),
                        {
                            "role": "system",
                            "content": f"工具已执行完毕，结果如下：\n{tool_summary_text}\n请直接向用户汇报执行结果与关键结论。",
                        },
                    ]
                    f_json: dict[str, Any] = {
                        "model": state["llm_model"],
                        "messages": followup_msgs,
                        "temperature": 0.4,
                    }
                    is_volc = "volces.com" in state["llm_base_url"]
                    if is_volc:
                        f_json["thinking"] = {"type": "disabled"}
                    with httpx.Client(timeout=24.0, trust_env=not is_volc) as client:
                        r2 = client.post(
                            state["llm_base_url"],
                            headers={"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"},
                            json=f_json,
                        )
                        r2.raise_for_status()
                        final_reply = _strip_think_tags(r2.json()["choices"][0]["message"].get("content") or "")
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
            lead_bubble_text=state.get("lead_bubble"),
            source_badges=state.get("source_badges", []),
            follow_up_bubble_text=state.get("follow_up_bubble"),
            user_reaction_emoji=state.get("user_reaction_emoji"),
            updated_preferred_title=state.get("updated_preferred_title"),
            state_deltas=state.get("state_deltas", {}),
        )

        if not state.get("defer_live_ollama_stream"):
            _persist_turn_records(db, profile, state, resp, trace)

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


def _persist_turn_records(
    db: Session,
    profile: UserProfile,
    state: AgentGraphState,
    resp: ChatTurnResponse,
    trace: AgentTurnTraceSchema,
) -> None:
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
    if resp.lead_bubble_text:
        db.add(
            ChatMessageRecord(
                session_id=state["session_id"],
                is_user=False,
                text=resp.lead_bubble_text,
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

    compiled, ckpt_backend_name = _build_compiled_graph(db, profile, allow_defer_stream=False)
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
    支持前置动作气泡 (`lead_bubble`) + Ollama / 云端模型实时逐 token 吐字 (`token`) + 持久化 `done`。
    """
    profile = db.get(UserProfile, "default_user")
    if profile is None:
        profile = UserProfile(id="default_user")
        db.add(profile)
        db.commit()

    init_state = _make_initial_state(req)
    compiled, ckpt_backend_name = _build_compiled_graph(db, profile, allow_defer_stream=True)
    cfg = {"configurable": {"thread_id": req.session_id}}

    final_resp_dict: dict[str, Any] | None = None
    openai_msgs: list[dict[str, Any]] = []
    history_msgs: list[dict[str, Any]] = []
    recalled_ctx: list[str] = []
    injected_tools_list: list[str] = []
    deferred_ollama = False

    for update in compiled.stream(init_state, config=cfg, stream_mode="updates"):
        for node_name, node_payload in update.items():
            if node_name == "assemble_5_inputs":
                openai_msgs = node_payload.get("openai_messages", [])
                history_msgs = node_payload.get("history_messages", [])
                recalled_ctx = node_payload.get("recalled_context", [])
                injected_tools_list = node_payload.get("injected_tools", [])
                yield "event: stage\ndata: " + json.dumps(
                    {
                        "node": "assemble_5_inputs",
                        "label": f"已组装 5 维输入（召回 {len(recalled_ctx)} 项上下文）",
                    },
                    ensure_ascii=False,
                ) + "\n\n"
            elif node_name == "agent_reason":
                deferred_ollama = bool(node_payload.get("defer_live_ollama_stream"))
                lead = node_payload.get("lead_bubble")
                if lead:
                    yield "event: lead_bubble\ndata: " + json.dumps({"text": lead}, ensure_ascii=False) + "\n\n"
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
                if final_resp_dict and not deferred_ollama:
                    reply_text = str(final_resp_dict.get("reply_text", ""))
                    for piece in _chunk_text_for_sse(reply_text, chunk_size=4):
                        yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"

    # 若命中本地 Ollama 实时流式推理，直接边生成边向前端推送 token！
    if deferred_ollama and final_resp_dict is not None:
        chunks: list[str] = []
        try:
            for piece in _stream_ollama_tokens(openai_msgs):
                chunks.append(piece)
                yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"
        except Exception:
            pass

        streamed_reply = "".join(chunks).strip()
        if not streamed_reply:
            clean = req.user_text.strip()
            if clean.startswith("【引用卡片：") and "】\n" in clean:
                clean = clean.split("】\n", 1)[1].strip()
            fb = plan_local_agent_turn(
                clean_input=clean,
                quoted_title=req.quoted_title,
                is_side_chat=req.is_side_chat,
                history_msgs=history_msgs,
                recalled_context=recalled_ctx,
                injected_tools=injected_tools_list,
                profile=profile,
                ckpt_backend_name=ckpt_backend_name,
            )
            streamed_reply = str(fb.get("draft_reply", "在呢，请说。"))
            if isinstance(final_resp_dict.get("trace"), dict):
                final_resp_dict["trace"]["engine_mode"] = fb.get("engine_mode", "LangGraph 对话引擎")
            for piece in _chunk_text_for_sse(streamed_reply, chunk_size=4):
                yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"

        final_resp_dict["reply_text"] = streamed_reply
        resp_obj = ChatTurnResponse.model_validate(final_resp_dict)
        _persist_turn_records(db, profile, init_state, resp_obj, resp_obj.trace)
        final_resp_dict = resp_obj.model_dump()

    snapshot = compiled.get_state(cfg)
    ckpt_id = snapshot.config.get("configurable", {}).get("checkpoint_id")

    if final_resp_dict is not None:
        resp = ChatTurnResponse.model_validate(final_resp_dict)
        resp.trace.checkpoint_id = ckpt_id
        resp.trace.checkpointer_backend = ckpt_backend_name
        yield "event: done\ndata: " + resp.model_dump_json() + "\n\n"
