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
from app.services.auto_memory_extractor import schedule_post_turn_memory_extraction
from app.services.djh2_model_router import (
    build_candidate_specs,
    complete_djh2_llm,
    needs_realtime_web_search,
    search_bocha_web,
    stream_djh2_llm_tokens,
)
from app.services.live_weather import fetch_live_weather_report, is_weather_query
from app.services.memory_rag import load_active_preference_memory, retrieve_scope_locked_context
from app.services.agent_extensions import extension_tools, execute_extension


class AgentGraphState(TypedDict, total=False):
    session_id: str
    user_text: str
    is_side_chat: bool
    disabled_skill_ids: list[str]
    model_tool_turn: bool
    extensions_available: bool
    assistant_message: dict[str, Any]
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
    defer_live_stream_mode: str | None
    planned_tool_calls: list[dict[str, Any]]
    draft_reply: str
    video_reply: str | None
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
        "2. 使用本轮实际提供的工具帮助用户查资料、查天气、管理任务与创作。只在工具确认成功后报告完成；未接通、返回空数据或依赖缺失时如实说明。付款、发信、发布等对外动作必须经过 Sentinel 确认，不能把计划、演示卡片或工具检索结果说成已经执行。\n"
        "3. 当用户提出缺关键要素的办事需求（如「订个票」「订机票」「帮我订餐厅」）：不要列 1/2/3 长篇教程，直接用两三句话简明确认核心信息（例如问清是机票、火车票、景区门票还是演出票，以及出发地、目的地、日期和出行人数，告诉用户“我先帮你查可选班次和票价”）。\n"
        "4. 回答普通知识、日常建议、算术、翻译、写文案或闲聊时，直接给出准确答案，绝不套用“核心判断”“立即可走的第一步”等生硬模板，少用多余星号列表。\n"
        "5. 视频创作缺少主体或画面主题时先询问主题；时长、比例和分辨率不能代替主题。讨论费用、询问功能、取消、普通确认和催进度不构成再次生成授权。只写脚本或提示词时不得调用视频生成。排队不是成片，失败时必须如实说明。\n"
        "6. 出游或周边行程规划：已知出发城市时主动给两套不同风格的合理方案，调用 plan_multi_route_map 生成地图卡片，并用时间线简述上午、中午、下午安排。城市未知先只问从哪里出发；不可默认郑州或把记忆中的城市当成实时定位。具体地址未知可明确以市中心估算；人数、偏好等可在给初步方案后再细化。不编造景区票价、榜单、评价或营业时间。地图车程不包含游玩时间；有路线失败必须说明。\n"
        "7. 用户接着说“帮我订餐”，先沿用刚才行程和已选方案，不要重新询问已知城市；方案未选只确认选哪条，再确认人数、用餐时间及忌口。可用 amap_search_places 查询沿途餐厅，但当前没有订座、外卖下单、购票或电话工具，必须说明只能查找与打开商家，不能说已预订、已拨号或点头后就会扣款。\n"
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


_DEFAULT_COMPLETE_DJH2_LLM = complete_djh2_llm


def _likely_needs_extension_tool_call(clean_text: str, state: AgentGraphState) -> bool:
    """
    仅当用户指令明确涉及外部扩展工具（飞书、高德路线/周边、Skill 技能读取、联网搜索调研/资料核查）时才走同步 Tool Calling；
    其余常规对话在 SSE 模式下直接走零缓冲逐 token 实时流式通道，把首字延迟 (TTFT) 压到亚秒级。
    """
    if not state.get("extensions_available"):
        return False
    if complete_djh2_llm is not _DEFAULT_COMPLETE_DJH2_LLM:
        return True
    low = clean_text.lower()
    if needs_realtime_web_search(clean_text):
        return True
    ext_keywords = (
        "飞书", "feishu", "lark", "云文档", "多维表格", "日程",
        "高德", "amap", "导航", "路线", "怎么走", "怎么去", "多远", "附近", "周边", "步行", "驾车", "骑行", "公交", "地铁", "经纬度",
        "skill", "技能", "脚本", "分镜", "视频策划", "调研", "核查", "资料", "搜一下", "联网", "最新", "新闻",
    )
    return any(k in low for k in ext_keywords)


def _build_compiled_graph(db: Session, profile: UserProfile, allow_defer_stream: bool = False):
    saver, ckpt_backend_name = get_checkpointer()

    def assemble_5_inputs(state: AgentGraphState) -> AgentGraphState:
        from app.services.personal_features import preferences
        prefs = preferences(db)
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
        if not prefs["memory_enabled"] or not prefs["history_enabled"]:
            recent_rows = []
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
            "query_live_weather（全球城市实时气象与空气质量 · 和风天气 / Open-Meteo）",
            "bocha_web_search（实时热点/新闻/金价/汇率联网检索 · Bocha）",
            *([] if state["is_side_chat"] else ["update_memory_preference（读写称呼与偏好 · 🔒 个人档案）"]),
            *([] if state["is_side_chat"] else ["update_for_you_feed（更新「猜你想要」推荐流）"]),
            "create_scheduled_task（定时推送与云端盯盘 · 🔒 任务与定时）",
            "create_sentinel_approval（对外动作预审 · 🔒 Sentinel 门禁）",
            "plan_multi_route_map（真实高德多方案行程地图）",
            "run_cloud_pc_task（真实 Linux 隔离任务，异步查询结果）",
            "generate_image（Seedream 5.0 Pro 2K 高清生图 · 归档影音库）",
            "generate_video（Seedance 2.5 有声短视频生成 · 归档影音库）",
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
            is_side_chat=state["is_side_chat"],
        )
        pref_mem = load_active_preference_memory(db, profile, state["is_side_chat"])
        openai_tools = build_openai_tool_schemas(state["is_side_chat"])
        if not prefs["memory_enabled"]:
            openai_tools = [t for t in openai_tools if t["function"]["name"] != "update_memory_preference"]
            injected_tools = [t for t in injected_tools if not t.startswith("update_memory_preference")]
        extra_tools, extension_prompt = extension_tools(state.get("disabled_skill_ids", []))
        openai_tools += extra_tools
        if not settings.aliyun_amap_enabled:
            # 未接通地图时不提供假地图；已经启用时由真实行程工具核实。
            openai_tools = [t for t in openai_tools if t["function"]["name"] != "plan_multi_route_map"]
            injected_tools = [t for t in injected_tools if not t.startswith("plan_multi_route_map")]
        injected_tools += [t["function"]["name"] for t in extra_tools]

        clean_user = state["user_text"].strip()
        if clean_user.startswith("【引用卡片：") and "】\n" in clean_user:
            clean_user = clean_user.split("】\n", 1)[1].strip()

        sys_prompt = _build_assistant_system_prompt(profile, pref_mem, recalled) + extension_prompt
        openai_messages = [
            {"role": "system", "content": sys_prompt},
            *history_msgs,
            {"role": "user", "content": clean_user},
        ]
        cand_specs = build_candidate_specs(
            user_text=clean_user,
            requested_model=state.get("llm_model"),
            override_base_url=state.get("llm_base_url"),
            override_api_key=state.get("llm_api_key"),
        )
        active_model_label = cand_specs[0].model_id if cand_specs else settings.ollama_model
        payload_preview = json.dumps(
            {
                "model": active_model_label,
                "candidate_pool": [c.model_id for c in cand_specs[:4]],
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
            "model_tool_turn": False,
            "extensions_available": bool(extra_tools),
            "assistant_message": {},
            "history_preview": history_preview,
            "injected_tools": injected_tools,
            "recalled_context": recalled,
            "preference_memory": pref_mem,
            "openai_messages": openai_messages,
            "openai_tools": openai_tools,
            "payload_preview": payload_preview,
            "defer_live_stream_mode": None,
            "video_reply": None,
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

        # 1) 实时天气检索优先（和风天气 QWeather 商用通道优先，自动降级 Open-Meteo）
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
                nuanced_msgs = [
                    {"role": "system", "content": sys_w},
                    *history_msgs[-4:],
                    {"role": "user", "content": clean},
                ]
                cloud_w = complete_djh2_llm(
                    user_text=clean,
                    messages=nuanced_msgs,
                    requested_model=state.get("llm_model"),
                    override_base_url=state.get("llm_base_url"),
                    override_api_key=state.get("llm_api_key"),
                )
                nuanced = (cloud_w or {}).get("content") or _call_ollama_sync(nuanced_msgs)
                if nuanced:
                    weather_reply = nuanced
            provider_lbl = rep.get("provider_label") or "和风天气 / Open-Meteo"
            return {
                "engine_mode": f"LangGraph + 实时气象检索 ({provider_lbl})",
                "planned_tool_calls": [
                    {"name": "query_live_weather", "args": {"city": rep["city"], "summary": rep["summary_text"]}}
                ],
                "lead_bubble": rep.get("lead_bubble"),
                "draft_reply": weather_reply,
                "source_badges": list(rep.get("sources") or ["和风天气", "天气网"]),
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
        # 文案/分镜请求先让模型读取 Skill，避免“写短视频脚本”误触收费视频生成。
        if state.get("extensions_available") and any(k in clean.lower() for k in ("skill", "技能", "脚本", "分镜", "视频策划")):
            det = None
        if det and any(
            tc.get("name") == "plan_multi_route_map" for tc in det.get("planned_tool_calls", [])
        ):
            det = None
        # 明确指定飞书时不得把本地演示日程或本地提醒说成飞书执行结果。
        if any(word in clean.lower() for word in ('飞书', 'feishu', 'lark')):
            det = None
        if det is not None:
            return det

        # 3) 沿用 samesoul-djh2 多供应商大模型路由池（Moonshot Kimi-K3.1-Pro + 百炼千问4-Max/DeepSeek-V4/GLM-5.3 + 方舟豆包）
        active_msgs = list(state.get("openai_messages", []))
        web_sources: list[str] = []
        if needs_realtime_web_search(clean) and not any(t["function"]["name"] == "bailian_search_tool" for t in state.get("openai_tools", [])):
            snippets, web_sources = search_bocha_web(clean)
            if snippets:
                active_msgs = [
                    {
                        "role": "system",
                        "content": active_msgs[0]["content"]
                        + f"\n【博查实时联网检索到的最新事实（请结合回答，简明准确）】\n{snippets}",
                    },
                    *active_msgs[1:],
                ]

        candidates = build_candidate_specs(
            user_text=clean,
            requested_model=state.get("llm_model"),
            override_base_url=state.get("llm_base_url"),
            override_api_key=state.get("llm_api_key"),
        )
        if candidates:
            if allow_defer_stream and not _likely_needs_extension_tool_call(clean, state):
                top_spec = candidates[0]
                return {
                    "engine_mode": f"LangGraph + {top_spec.display_name} ({top_spec.provider_name})",
                    "defer_live_stream_mode": "djh2",
                    "openai_messages": active_msgs,
                    "source_badges": web_sources,
                    "planned_tool_calls": [],
                    "draft_reply": "",
                    "suggestions": [],
                }
            res = complete_djh2_llm(
                user_text=clean,
                messages=active_msgs,
                tools=state.get("openai_tools"),
                requested_model=state.get("llm_model"),
                override_base_url=state.get("llm_base_url"),
                override_api_key=state.get("llm_api_key"),
            )
            if res is not None:
                used_spec = res["spec"]
                return {
                    "engine_mode": f"LangGraph + {used_spec.display_name} ({used_spec.provider_name})",
                    "openai_messages": active_msgs,
                    "source_badges": web_sources,
                    "planned_tool_calls": res.get("tool_calls") or [],
                    "model_tool_turn": True,
                    "assistant_message": res.get("assistant_message") or {},
                    "draft_reply": res.get("content") or "",
                    "suggestions": [],
                }

        # 4) 本机真实大模型 Ollama (qwen3.8:latest) 终极兜底
        if settings.ollama_enabled:
            if allow_defer_stream:
                return {
                    "engine_mode": f"LangGraph + 本地大模型 ({settings.ollama_model})",
                    "defer_live_stream_mode": "ollama",
                    "openai_messages": active_msgs,
                    "source_badges": web_sources,
                    "planned_tool_calls": [],
                    "draft_reply": "",
                    "suggestions": [],
                }
            ollama_reply = _call_ollama_sync(active_msgs)
            if ollama_reply:
                return {
                    "engine_mode": f"LangGraph + 本地大模型 ({settings.ollama_model})",
                    "source_badges": web_sources,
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
        video_reply = None
        gen_media_raw = None
        updated_title = None
        deltas: dict[str, Any] = {}

        messages = list(state.get("openai_messages", []))
        pending = state.get("planned_tool_calls", [])
        draft = state.get("draft_reply", "")
        assistant_message = state.get("assistant_message", {})
        model_turn = state.get("model_tool_turn", False)
        allowed = {t["function"]["name"] for t in state.get("openai_tools", [])}
        video_executed = False
        for round_index in range(min(max(settings.agent_tool_max_rounds, 1), 10)):
            if not pending:
                break
            # 保留调用 ID 与模型 reasoning_content，保证多轮 tool 协议完整。
            calls = [{**tc, "id": tc.get("id") or f"call_{round_index}_{i}"} for i, tc in enumerate(pending[:8])]
            if model_turn:
                messages.append({"role": "assistant", "content": draft or None,
                    **({"reasoning_content": assistant_message["reasoning_content"]} if assistant_message.get("reasoning_content") else {}),
                    "tool_calls": [{"id": tc["id"], "type": "function", "function": {
                        "name": tc["name"], "arguments": json.dumps(tc.get("args", {}), ensure_ascii=False)}} for tc in calls]})
            for tc in calls:
                args = tc.get("args", {})
                if not isinstance(args, dict):
                    ext = {"isError": True, "error": "工具参数必须为 JSON 对象"}
                elif tc["name"] in allowed or not model_turn:
                    ext = execute_extension(tc["name"], args, state.get("disabled_skill_ids", []))
                else:
                    ext = {"isError": True, "error": "工具不在本轮授权范围"}
                if ext is not None:
                    result_text = json.dumps(ext, ensure_ascii=False)
                    log_obj = ToolCallLogSchema(tool_name=tc["name"], arguments_json=json.dumps(args, ensure_ascii=False),
                        result_summary=("调用失败：" if ext.get("isError") else "调用成功：") + result_text[:1200],
                        scope_lock="本轮授权技能" if tc["name"] == "read_skill" else ("飞书 OAuth · 本人授权日历只读" if tc["name"].startswith("feishu_") else "阿里云 MCP · 当前任务参数"))
                    res = {"log": log_obj}
                else:
                    if tc["name"] == "generate_video" and video_executed:
                        res = {"log": ToolCallLogSchema(tool_name=tc["name"], arguments_json=json.dumps(args, ensure_ascii=False),
                            result_summary="本轮视频任务已处理，已阻止重复提交。", scope_lock="当前会话 · 视频创作")}
                    else:
                        res = execute_tool_with_scope_lock(db=db, profile=profile, tool_name=tc["name"], args=args,
                                                          is_side_chat=state["is_side_chat"], session_id=state["session_id"])
                        if tc["name"] == "generate_video":
                            video_executed = True
                    log_obj = res["log"]
                    # 地图描述符是用于客户端恢复的编码，模型直接读取结构化地点与路段。
                    result_text = json.dumps({k: (v.model_dump() if hasattr(v, "model_dump") else v) for k, v in res.items() if k != "rich_widget_type"}, ensure_ascii=False, default=str)
                if tc["name"] in {"generate_video", "run_cloud_pc_task"}:
                    video_reply = video_reply or res.get("assistant_reply") or res.get("task_result_summary")
                logs_raw.append(log_obj.model_dump())
                if model_turn:
                    messages.append({"role": "tool", "tool_call_id": tc["id"], "content": result_text[:28000]})
                rich_type = rich_type or res.get("rich_widget_type")
                act_label = act_label or res.get("action_label")
                act_route = act_route or res.get("action_route")
                task_summary = task_summary or res.get("task_result_summary")
                if res.get("generated_media") is not None and gen_media_raw is None:
                    gen_media_raw = res["generated_media"].model_dump()
                updated_title = updated_title or res.get("updated_preferred_title")
                if res.get("state_delta"):
                    deltas.update(res["state_delta"])
            if not model_turn:
                break
            last_round = round_index + 1 == min(max(settings.agent_tool_max_rounds, 1), 10)
            if last_round:
                messages.append({"role": "system", "content": "工具调用已到本轮上限。请根据已有结果作答，说明尚未完成的部分，不得声称未执行操作成功。"})
            followup = complete_djh2_llm(user_text=state["user_text"], messages=messages,
                tools=None if last_round else state.get("openai_tools"), requested_model=state.get("llm_model"),
                override_base_url=state.get("llm_base_url"), override_api_key=state.get("llm_api_key"))
            if followup is None:
                draft = "已取得部分工具结果，但模型整理结果失败，请重试。"
                break
            draft = followup.get("content") or ""
            assistant_message = followup.get("assistant_message") or {}
            pending = followup.get("tool_calls") or []
            if last_round:
                draft = draft or "工具调用已达上限，任务尚未全部完成。"
                break

        return {
            "video_reply": video_reply,
            "tool_logs_raw": logs_raw,
            "openai_messages": messages,
            "draft_reply": draft,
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
        final_reply = (state.get("video_reply") or state.get("draft_reply") or "").strip()

        # 若非延后流式且仍为空，执行回退合成
        defer_mode = state.get("defer_live_stream_mode")
        if not defer_mode and not final_reply:
            if logs:
                tool_summary_text = "\n".join(f"- {lg.tool_name}: {lg.result_summary}" for lg in logs)
                followup_msgs = [
                    *state.get("openai_messages", []),
                    {
                        "role": "system",
                        "content": f"工具已执行完毕，结果如下：\n{tool_summary_text}\n请直接向用户汇报执行结果与关键结论。",
                    },
                ]
                res2 = complete_djh2_llm(
                    user_text=state["user_text"],
                    messages=followup_msgs,
                    requested_model=state.get("llm_model"),
                    override_base_url=state.get("llm_base_url"),
                    override_api_key=state.get("llm_api_key"),
                )
                if res2 and res2.get("content"):
                    final_reply = res2["content"]
            if not final_reply:
                final_reply = (
                    f"{profile.preferred_title}，本次工具结果：" + "；".join(lg.result_summary for lg in logs)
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
            follow_up_bubble_text=None if state.get("video_reply") else state.get("follow_up_bubble"),
            user_reaction_emoji=None if state.get("video_reply") else state.get("user_reaction_emoji"),
            updated_preferred_title=state.get("updated_preferred_title"),
            state_deltas=state.get("state_deltas", {}),
        )

        if not defer_mode:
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
            source_badges_json=json.dumps(resp.source_badges, ensure_ascii=False) if resp.source_badges else None,
            trace_json=trace.model_dump_json(),
        )
    )
    profile.intimacy_score += 3
    db.commit()

    # 对话主路径落库完成后，后台异步提炼个人长期记忆（0ms 阻塞）
    schedule_post_turn_memory_extraction(
        session_id=state["session_id"],
        user_text=state["user_text"],
        assistant_text=resp.reply_text,
        is_side_chat=bool(state.get("is_side_chat", False)),
    )


def _make_initial_state(req: ChatTurnRequest) -> AgentGraphState:
    return {
        "session_id": req.session_id,
        "user_text": req.user_text,
        "is_side_chat": req.is_side_chat,
        "disabled_skill_ids": req.disabled_skill_ids,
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
    defer_mode: str | None = None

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
                defer_mode = node_payload.get("defer_live_stream_mode")
                if node_payload.get("openai_messages"):
                    openai_msgs = node_payload["openai_messages"]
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
                if final_resp_dict and not defer_mode:
                    reply_text = str(final_resp_dict.get("reply_text", ""))
                    for piece in _chunk_text_for_sse(reply_text, chunk_size=4):
                        yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"

    # 若命中云端 samesoul-djh2 多模型路由池或本地 Ollama 实时流式推理，边生成边向前端逐 token 推送！
    if defer_mode and final_resp_dict is not None:
        chunks: list[str] = []
        clean_for_route = req.user_text.strip()
        if clean_for_route.startswith("【引用卡片：") and "】\n" in clean_for_route:
            clean_for_route = clean_for_route.split("】\n", 1)[1].strip()

        if defer_mode == "djh2":
            try:
                used_spec, token_iter = stream_djh2_llm_tokens(
                    user_text=clean_for_route,
                    messages=openai_msgs,
                    requested_model=init_state.get("llm_model"),
                    override_base_url=init_state.get("llm_base_url"),
                    override_api_key=init_state.get("llm_api_key"),
                )
                if used_spec is not None and isinstance(final_resp_dict.get("trace"), dict):
                    final_resp_dict["trace"]["engine_mode"] = (
                        f"LangGraph + {used_spec.display_name} ({used_spec.provider_name})"
                    )
                for piece in token_iter:
                    chunks.append(piece)
                    yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"
            except Exception:
                pass

        # 若云端全部暂不可用或指定 Ollama，无缝回退本机 Ollama 逐 token 吐字
        if not chunks and settings.ollama_enabled:
            try:
                if isinstance(final_resp_dict.get("trace"), dict):
                    final_resp_dict["trace"]["engine_mode"] = f"LangGraph + 本地大模型 ({settings.ollama_model})"
                for piece in _stream_ollama_tokens(openai_msgs):
                    chunks.append(piece)
                    yield "event: token\ndata: " + json.dumps({"delta": piece}, ensure_ascii=False) + "\n\n"
            except Exception:
                pass

        streamed_reply = "".join(chunks).strip()
        if not streamed_reply:
            fb = plan_local_agent_turn(
                clean_input=clean_for_route,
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
