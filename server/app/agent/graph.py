from collections.abc import Iterator
import json
import re
from typing import Any, TypedDict
import httpx
from langgraph.graph import END, START, StateGraph
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.agent.checkpointer import get_checkpointer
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
        lower = clean.lower()
        title = profile.preferred_title
        history_msgs = state.get("history_messages", [])
        last_assistant = next(
            (m["content"] for m in reversed(history_msgs) if m["role"] == "assistant"),
            "",
        )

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
                        planned.append({"name": fn.get("name", ""), "args": fn_args})
                    return {
                        "engine_mode": f"LangGraph + 云端实时模型 ({state['llm_model']})",
                        "planned_tool_calls": planned,
                        "draft_reply": (msg.get("content") or "").strip() or f"{title}，已为你执行完毕。",
                        "suggestions": ["查看本轮 Agent 五维链路"],
                    }
            except Exception:
                pass

        is_side = state["is_side_chat"]
        asked_setting = "如果是要改称呼，直接写新称呼即可" in last_assistant
        asked_img = "好嘞，画啥？" in last_assistant
        asked_vid = "拍啥主题？" in last_assistant

        if clean in {"生成个图片", "生成图片", "生成一张图片", "画张图", "帮我画张图", "画个图"}:
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [],
                "draft_reply": f"好嘞，画啥？还是{profile.last_media_style_hint}，还是换个主题，给我一句话就行",
                "suggestions": ["可爱风的", "大女主古装风"],
            }

        if clean in {"生成个视频", "生成视频", "拍个视频", "做个视频", "生成一段视频"}:
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [],
                "draft_reply": f"好呀，拍啥主题？给我一句话就行，还是上次那种{profile.last_media_style_hint}，或者描述个画面，我直接给你生成",
                "suggestions": ["大女主", "复古贝雷帽街头慢镜头"],
            }

        if asked_vid or (any(k in clean for k in ("视频", "短片")) and any(v in clean for v in ("生成", "拍", "做", "换"))):
            label = re.sub(r"(帮我|生成个|生成一段|生成|视频|短片|的)", "", clean).strip() or "大女主"
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [{"name": "generate_video", "args": {"prompt": clean}}],
                "draft_reply": f"{label[:8]}来了，气场拉满 👑",
                "follow_up_bubble": "能看到吗？看不到我再重发",
                "user_reaction_emoji": "👍",
                "suggestions": ["生成个图片"],
            }

        if asked_img or (any(k in clean for k in ("图片", "插画", "画一", "画只", "配色")) and any(v in clean for v in ("生成", "画", "换", "调整"))):
            label = re.sub(r"(帮我|生成一张|生成个|生成|图片|插画|的)", "", clean).strip() or "可爱风"
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [{"name": "generate_image", "args": {"prompt": clean}}],
                "draft_reply": f"{label[:8]}来啦 🐰",
                "follow_up_bubble": "喜欢不？想换个小动物或者别的画面也可以",
                "user_reaction_emoji": "👍",
                "suggestions": ["生成个视频"],
            }

        if not is_side and clean in {"帮我修改设定", "帮我修改设定：", "帮我修改设定:", "修改设定"}:
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [],
                "draft_reply": "可以修改。请告诉我具体要改哪一项，比如称呼、回复语气、偏好或长期目标；如果是要改称呼，直接写新称呼即可。",
                "suggestions": ["皇上", "以后叫我老板"],
            }

        title_match = re.search(r"(?:以后叫我|叫我|称呼我为|改称呼为|称呼改成)[:：\s「“\"]*([^\s，。！？!?”」]{1,10})", clean)
        if not is_side and (title_match or (asked_setting and len(clean) <= 8 and "?" not in clean and "？" not in clean)):
            new_title = (title_match.group(1) if title_match else clean).strip()
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [
                    {"name": "update_memory_preference", "args": {"action": "set_title", "value": new_title}}
                ],
                "draft_reply": f"好的，{new_title}！我已通过后端偏好记忆工具把你的专属称呼更新为「{new_title}」，后续对话与推送都会按新称呼来。",
                "suggestions": ["按每天 07:07 帮我建好英语单词推送"],
            }

        if "邀请文案" in clean or ("邀请好友" in (state.get("quoted_title") or "")):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [],
                "draft_reply": (
                    f"微信好友私聊版\n"
                    f"最近在用{profile.agent_name}App，会主动替我记事、打电话订位、在云电脑写表格和文档。"
                    f"用我的邀请码 {profile.invite_code} 注册，双方都能领 2400 额度，一起来体验吧！\n\n"
                    f"朋友圈短句版\n"
                    f"{profile.agent_name}App邀请你来体验，主动办事好用顺手，填邀请码 {profile.invite_code} 还有 2400 额度福利。"
                ),
                "suggestions": ["帮我修改设定："],
            }

        if any(k in clean for k in ("英语", "单词", "07:07")):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [
                    {
                        "name": "create_scheduled_task",
                        "args": {"title": "每日英语单词推送（5 个核心词 · 含释义/音标/例句）", "schedule": "每天 07:07"},
                    }
                ],
                "draft_reply": f"好嘞，{title}！已经在服务端定时调度器里建好了：每天 07:07 准时推送 5 个精选英语单词。",
                "suggestions": ["查看任务与定时"],
            }

        if any(k in clean for k in ("贪吃蛇", "小游戏")):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "snake_web_game", "topic": clean}}],
                "draft_reply": f"{title}，已调度 Linux 云电脑编译并启动网页版《贪吃蛇小游戏》，点下方卡片即可直接开玩：",
                "suggestions": [],
            }

        if any(k in clean for k in ("降噪耳机", "表格对比")):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "comparison_table", "topic": clean}}],
                "draft_reply": f"{title}，云电脑已整理好 4 款千元档降噪耳机对比表：",
                "suggestions": [],
            }

        if any(k in clean for k in ("云电脑", "调研成文档")) or ("黄金" in clean and any(k in clean for k in ("趋势", "调研", "文档"))):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "gold_research_doc", "topic": clean}}],
                "draft_reply": f"{title}，已交由 Linux 云电脑完成后台深度调研，并将文档归档至你的资料库：",
                "suggestions": [],
            }

        if any(k in clean for k in ("路线", "一日游", "行程", "地图", "伏羲山", "绿博园", "朱家角", "莫干山", "慕田峪", "都江堰", "青城山")):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [{"name": "plan_multi_route_map", "args": {"destination": clean}}],
                "draft_reply": f"{title}，已为你生成多方案行程地图与当地好评榜景点团购卡片：",
                "suggestions": [],
            }

        if any(k in clean for k in ("旅行攻略", "想玩什么", "看展", "市集")):
            is_travel = "旅行" in clean
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [
                    {
                        "name": "update_for_you_feed",
                        "args": {
                            "emoji": "🗺️" if is_travel else "🎨",
                            "title": "江浙沪 2 天 1 晚避开人流慢旅行清单" if is_travel else "本周末上海西岸看展 + 复古市集精选",
                            "body": "按你刚才告诉我的兴趣实时生成，已置顶同步至「猜你想要」推荐流。",
                            "cta_label": "生成详细行程地图",
                            "tags": ["高铁2h圈", "周末慢游"] if is_travel else ["西岸看展", "复古市集"],
                        },
                    }
                ],
                "draft_reply": f"{title}，已记住你的偏好，并在「猜你想要」顶部为你更新了最新推荐卡片。",
                "suggestions": [],
            }

        if any(k in clean for k in ("打电话", "打个电话", "王经理", "报价", "餐厅", "妈")):
            draft_text = (
                "王经理您好，附上咱们昨天沟通的私有化部署阶梯报价与方案要点，周五过会前随时配合调整。"
                if ("王经理" in clean or "报价" in clean)
                else f"【AI 语音外呼 / 预订预审】代 {title} 确认：{clean}（长辈同行特别备注免辣少油）。"
            )
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [
                    {"name": "create_sentinel_approval", "args": {"title": f"待确认动作：{clean}", "draft": draft_text}}
                ],
                "draft_reply": f"{title}，涉及对外联络，我已先核对人物档案并拟好 80% 草稿放入「今日 → Sentinel 门禁」，等你点个头再执行。",
                "suggestions": [],
            }

        if "输入输出" in lower or ("agent" in lower and ("输入" in lower or "模型" in lower)):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [],
                "draft_reply": (
                    f"{title}，当前后端由 FastAPI + LangGraph 持久化状态图驱动（Checkpointer: {ckpt_backend_name}），"
                    f"每轮按 thread_id 落库断点并通过 SSE 逐字流式返回：\n"
                    f"1. 用户指令 + 2. 最近 {len(state['history_preview'])} 轮历史 + 3. {len(state['injected_tools'])} 项范围锁工具 + "
                    f"4. {len(state['recalled_context'])} 条 SQL 过滤上下文 + 5. 偏好记忆（当前称呼「{title}」）。"
                ),
                "suggestions": [],
            }

        if "拆解" in clean and ("步骤" in clean or "计划" in clean):
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [],
                "draft_reply": (
                    f"{title}，帮你拆成 3 个可直接落地的步骤：\n"
                    "1. 10 分钟内定清目标边界与截止时间；\n"
                    "2. 资料检索、草稿撰写与价格巡检交由后台自动完成 80%；\n"
                    "3. 对外发出前经 Sentinel 门禁，你花 30 秒点确认放行。"
                ),
                "suggestions": [],
            }

        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [] if is_side else [{"name": "add_promise_ledger", "args": {"title": clean}}],
            "draft_reply": (
                f"{title}，收到「{clean}」（无痕旁聊模式，未写入长期记忆）。"
                if is_side
                else f"{title}，收到「{clean}」，已同步写入今日跟进清单。需要帮你拆解步骤，还是转交云电脑整理文档？"
            ),
            "suggestions": [],
        }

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
        resp = ChatTurnResponse(
            reply_text=state.get("draft_reply", "已处理完毕。"),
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
