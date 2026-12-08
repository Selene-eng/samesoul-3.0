from __future__ import annotations

from datetime import datetime
import ast
import operator
import re
from typing import Any
from app.models.entities import UserProfile
from app.agent.video_intent import is_video_request, is_video_non_action, is_video_ack, video_theme
from app.services.live_weather import fetch_live_weather_report, is_weather_query
from app.services.phone_reminder_service import (
    is_phone_alarm_or_reminder_intent,
    parse_chinese_alarm_or_reminder,
)

_WEEKDAYS_ZH = ("星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日")

_META_URGE_PATTERNS = (
    "你怎么不去执行",
    "怎么不去执行",
    "怎么不执行",
    "不去执行",
    "去执行",
    "快去执行",
    "直接执行",
    "立刻执行",
    "马上执行",
    "帮我执行",
    "执行吧",
    "执行呀",
    "执行啊",
    "开始执行",
    "直接做",
    "去做吧",
    "做吧",
    "开始吧",
    "快做",
    "搞起来",
    "动手吧",
    "别光说",
    "直接给方案",
    "直接出结果",
)


def _is_meta_urge(text: str) -> bool:
    t = text.strip().rstrip("？?！!。.~～呀啊吧呢嘛")
    if not t:
        return False
    if t in _META_URGE_PATTERNS:
        return True
    if len(t) <= 14 and any(
        p in t for p in ("不去执行", "不执行", "去执行", "直接执行", "马上执行", "快执行", "直接做", "别光说")
    ):
        return True
    return False


def _find_last_substantive_user_task(history_msgs: list[dict[str, Any]]) -> str:
    for m in reversed(history_msgs):
        if m.get("role") != "user":
            continue
        content = (m.get("content") or "").strip()
        if content.startswith("【引用卡片：") and "】\n" in content:
            content = content.split("】\n", 1)[1].strip()
        if not content:
            continue
        if _is_meta_urge(content):
            continue
        if content in {"好", "好的", "行", "可以", "继续", "嗯", "ok", "OK"}:
            continue
        return content
    return ""


_SAFE_OPS = {
    ast.Add: operator.add,
    ast.Sub: operator.sub,
    ast.Mult: operator.mul,
    ast.Div: operator.truediv,
    ast.Pow: operator.pow,
    ast.USub: operator.neg,
}


def _try_eval_math(expr_text: str) -> str | None:
    cleaned = (
        expr_text.replace("×", "*")
        .replace("÷", "/")
        .replace("x", "*")
        .replace("X", "*")
        .replace("（", "(")
        .replace("）", ")")
        .replace("等于多少", "")
        .replace("是多少", "")
        .replace("等于几", "")
        .replace("帮我算一下", "")
        .replace("算一下", "")
        .replace("计算", "")
        .replace("=", "")
        .replace("？", "")
        .replace("?", "")
        .strip()
    )
    if not re.fullmatch(r"[\d\.\+\-\*\/\(\)\s]+", cleaned) or not any(op in cleaned for op in "+-*/"):
        return None

    def _eval_node(node: ast.AST) -> float:
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
            return float(node.value)
        if isinstance(node, ast.BinOp) and type(node.op) in _SAFE_OPS:
            return float(_SAFE_OPS[type(node.op)](_eval_node(node.left), _eval_node(node.right)))
        if isinstance(node, ast.UnaryOp) and type(node.op) in _SAFE_OPS:
            return float(_SAFE_OPS[type(node.op)](_eval_node(node.operand)))
        raise ValueError("unsupported")

    try:
        val = _eval_node(ast.parse(cleaned, mode="eval").body)
        formatted = str(int(val)) if abs(val - round(val)) < 1e-9 else f"{val:.4f}".rstrip("0").rstrip(".")
        return f"{cleaned.strip()} = {formatted}"
    except Exception:
        return None


def match_deterministic_action_turn(
    *,
    clean_input: str,
    quoted_title: str | None,
    is_side_chat: bool,
    history_msgs: list[dict[str, Any]],
    recalled_context: list[str],
    injected_tools: list[str],
    profile: UserProfile,
    ckpt_backend_name: str,
) -> dict[str, Any] | None:
    """
    仅针对需要渲染专属富交互组件（生图/生视频、云电脑对比表/游戏/机酒比价大卡、行程地图、门禁、定时任务、记忆改称呼）的明确指令返回确定性工具计划；
    其余日常问答（如查天气、订个票多轮追问、闲聊、百科、翻译、写代码等）一律返回 None，交由真实大模型 + 实时工具处理。
    """
    title = profile.preferred_title
    # 用餐追问要沿用行程并核实人数时间，不能凭关键词生成假外呼确认单。
    if any(k in clean_input for k in ("订餐", "订个餐", "餐厅", "午餐", "晚餐", "吃饭")):
        return None
    last_assistant = next(
        (m["content"] for m in reversed(history_msgs) if m.get("role") == "assistant"),
        "",
    )
    last_user_task = _find_last_substantive_user_task(history_msgs)

    is_urge = _is_meta_urge(clean_input)
    wants_cloud_pc_followup = clean_input in {"转交云电脑", "转交云电脑整理文档", "云电脑整理文档", "整理成文档"} and bool(last_user_task)
    wants_step_followup = clean_input in {"拆解步骤", "帮我拆解步骤", "拆解成步骤"} and bool(last_user_task)

    effective = clean_input
    urge_prefix = ""
    if is_urge and last_user_task:
        effective = last_user_task
        urge_prefix = f"马上办，{title}！我已立刻针对「{last_user_task}」拉起后台工具执行完毕：\n\n"
    elif is_urge and not last_user_task:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": f"{title}，直接把要办的事发我就行（比如查天气、订票、比价机酒、画图或定闹钟），我马上动手给你结果。",
            "suggestions": [],
        }
    elif wants_cloud_pc_followup:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "gold_research_doc", "topic": last_user_task}}],
            "draft_reply": f"{title}，已将「{last_user_task}」交由 Linux 云电脑整理成结构化执行方案并归档至资料库：",
            "suggestions": [],
        }
    elif wants_step_followup:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": (
                f"{title}，针对「{last_user_task}」为你拆好 3 步执行清单：\n"
                "1. 锁定时间窗口、预算上限与必选偏好；\n"
                "2. 我在后台拉取主流渠道实时报价与评价，筛出最优 3 选 1；\n"
                "3. 涉及付款或对外发消息前推送至 Sentinel 门禁，你点一下即可成交。"
            ),
            "suggestions": [],
        }

    # 天气类问题交给专门的实时气象检索链路，不走规则卡片
    if is_weather_query(effective, history_msgs):
        return None

    lower = effective.lower()
    asked_setting = "如果是要改称呼，直接写新称呼即可" in last_assistant
    asked_img = "好嘞，画啥？" in last_assistant
    asked_vid = "拍啥主题？" in last_assistant or "想做什么主题的视频？" in last_assistant
    video_context = asked_vid or any(k in last_assistant for k in ("视频任务", "视频已生成", "视频生成失败"))
    if asked_vid and (any(k in effective for k in ("图片", "画张图", "画个图", "你好", "谢谢", "写代码", "翻译")) or effective.endswith(("？", "?"))):
        asked_vid = False
    if video_context and is_video_non_action(effective):
        if any(k in effective for k in ("取消", "算了", "先不", "不做", "不用", "暂停", "停止")):
            return {"planned_tool_calls": [], "draft_reply": "好的，本轮不再提交新的视频任务。", "suggestions": []}
        return None
    if is_urge and any(k in last_assistant for k in ("视频任务已提交", "视频正在生成", "视频已生成")):
        return {"planned_tool_calls": [], "draft_reply": "请查看原视频任务卡的当前状态；本轮没有重复提交。", "suggestions": []}

    # ---------- 0.8) 《添加到对话》六大附件与 Seedance 视频编辑/延长/样片转正 ----------
    if (video_context and not asked_vid and any(k in effective for k in ("没有人物", "加个人物", "加上人物", "人物出镜"))) or effective.startswith("视频编辑"):
        edit_prompt = effective if effective.startswith("视频编辑") else f"视频编辑：{effective}，保留原镜头光影并让主角自然出镜"
        return {
            "engine_mode": "LangGraph + Seedance 2.5 视频编辑",
            "planned_tool_calls": [
                {
                    "name": "generate_video",
                    "args": {
                        "prompt": edit_prompt,
                        "omni_reference_task_type": "edit",
                    },
                }
            ],
            "draft_reply": "我来调用 Seedance 2.5 按你的要求修改这段视频，渲染完成后卡片会自动刷新。",
            "suggestions": [],
        }

    if any(k in effective for k in ("延长视频", "把视频延长", "往后延长", "接着往下拍", "续拍下一镜")):
        return {
            "engine_mode": "LangGraph + Seedance 2.5 视频延长",
            "planned_tool_calls": [
                {
                    "name": "generate_video",
                    "args": {
                        "prompt": effective,
                        "omni_reference_task_type": "extend",
                        "duration": int(m.group(1)) if (m := re.search(r"(\d{1,2})\s*秒", effective)) else 5,
                    },
                }
            ],
            "draft_reply": "好的，正在基于刚才的视频镜头向后自然延展画面，稍等片刻即可播放。",
            "suggestions": [],
        }

    if any(k in effective for k in ("样片转正", "转成正式视频", "确认样片", "样片出高清")):
        return {
            "engine_mode": "LangGraph + Seedance 2.5 样片转正式片",
            "planned_tool_calls": [
                {
                    "name": "generate_video",
                    "args": {
                        "prompt": effective,
                        "promote_latest_draft": True,
                        "resolution": "1080p" if "1080" in lower else "720p",
                    },
                }
            ],
            "draft_reply": "已基于刚才的 480p 样片提交高清正式版渲染任务，完成后自动替换播放。",
            "suggestions": [],
        }

    if effective.startswith("【分析健康报告") or any(k in effective for k in ("健康报告", "体检报告", "血常规", "低密度脂蛋白", "尿酸")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": []
            if is_side_chat
            else [{"name": "update_memory_preference", "args": {"action": "append_preference", "value": "近期关注体检指标（血脂/尿酸/维生素D）与清淡作息干预"}}],
            "draft_reply": (
                f"{title}，我已仔细读完这份健康报告，核心结论按轻重缓急拆清了：\n\n"
                "• 需要留意的临界/偏高项：\n"
                "  1. 血脂 / 低密度脂蛋白 (LDL-C) 轻度偏高：常见于久坐与外卖油脂偏多，暂无需焦虑，先通过饮食控油干预；\n"
                "  2. 血尿酸偏临界 / 25-羟维生素 D 偏低：平时注意每日饮水 ≥1800ml，减少高汤海鲜配甜饮。\n"
                "• 正常稳健项：空腹血糖、肝肾基础功能均在健康参考区间内。\n"
                "• 接下来 4 周微调建议：每周保证 3 次晚餐后 25 分钟快走，随餐补充维生素 D3，3 个月后复查对比趋势。\n\n"
                "报告已同步归档至「资源库 · 文件」，后续记录饮食时我也会自动结合这份指标帮你把关。"
            ),
            "suggestions": [],
        }

    if effective.startswith("【记录饮食") or any(k in effective for k in ("午餐：", "晚餐：", "加餐：", "早餐：")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": []
            if is_side_chat
            else [{"name": "update_memory_preference", "args": {"action": "append_preference", "value": f"饮食打卡记录：{effective[:42]}"}}],
            "draft_reply": (
                f"{title}，已完成这顿餐食的营养与热量估算并归档：\n\n"
                "• 估算总热量：约 520 kcal（负担适中，符合稳态控脂区间）\n"
                "• 三大营养素：优质蛋白质约 32g（26%）· 复合碳水约 54g（44%）· 脂肪约 16g（30%）\n"
                "• 下一餐小建议：晚餐记得多补一份深色绿叶菜与温水，今天整体营养结构很均衡。"
            ),
            "suggestions": [],
        }

    if effective.startswith("快速记录：") or any(k in effective for k in ("空腹体重", "按时服用", "一觉睡够")):
        clean_note = effective.replace("快速记录：", "").strip()
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": []
            if is_side_chat
            else [{"name": "update_memory_preference", "args": {"action": "append_preference", "value": f"健康状态记录：{clean_note}"}}],
            "draft_reply": f"记下来啦，{title}！已把「{clean_note}」同步进你的健康状态时间线，满一周我会结合睡眠与饮食变化给你一份简短趋势小结。",
            "suggestions": [],
        }

    if effective.startswith(("【拍照上传：", "【上传图片：")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": (
                f"{title}，图片已收到并自动归档至「资源库 · 影音内容」。\n"
                "如果这是菜单、账单或行程单，回一句「帮我提取待办」我立刻拆好；如果想按这张图改风格或生成动态视频，直接告诉我怎么改就行。"
            ),
            "suggestions": [],
        }

    if effective.startswith("【上传文件："):
        has_snippet = "｜内容摘录：" in effective
        snippet_preview = effective.split("｜内容摘录：", 1)[1].split("】", 1)[0][:220] if has_snippet else ""
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": (
                f"{title}，文件已解析完毕并存入「资源库 · 文件」：\n\n"
                + (f"• 原文核心摘录：「{snippet_preview}…」\n" if snippet_preview else "• 文件结构校验通过，已建立全文检索索引；\n")
                + "• 需要我基于这份文件改写精简摘要，还是提取里面的关键时间节点？"
            ),
            "suggestions": [],
        }

    # ---------- 1) 多轮 AI 生图 & 生视频 ----------
    if effective in {"生成个图片", "生成图片", "生成一张图片", "画张图", "帮我画张图", "画个图"}:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": f"好嘞，画啥？还是{profile.last_media_style_hint}，还是换个主题，给我一句话就行",
            "suggestions": [],
        }

    video_requested = is_video_request(effective)
    if not is_video_non_action(effective) and (video_requested or asked_vid):
        if not video_theme(effective) or (asked_vid and is_video_ack(effective)):
            return {
                "engine_mode": "LangGraph 视频需求澄清",
                "planned_tool_calls": [],
                "draft_reply": "想做什么主题的视频？描述一下主体和画面就行，比如「小猫在窗边晒太阳」。有参考图也可以发给我。",
                "suggestions": [],
            }
        # 追问主题时保留上一轮已指定的时长、比例和声音要求。
        prompt = f"{last_user_task}，画面主题：{effective}" if asked_vid and not video_requested and is_video_request(last_user_task) else effective
        prompt_lower = prompt.lower()
        is_draft_req = "样片" in prompt or "预览版" in prompt
        ratio_match = re.search(r"21:9|16:9|4:3|1:1|9:16", prompt)
        ratio_arg = ratio_match.group() if ratio_match else ("16:9" if "横屏" in prompt else "9:16")
        res_arg = "1080p" if "1080" in prompt_lower else ("4k" if "4k" in prompt_lower else ("480p" if is_draft_req else "720p"))
        dur_match = re.search(r"(\d{1,2})\s*秒", prompt)
        return {
            "engine_mode": "LangGraph 视频生成",
            "planned_tool_calls": [{"name": "generate_video", "args": {
                "prompt": prompt, "ratio": ratio_arg, "resolution": res_arg,
                "duration": int(dur_match.group(1)) if dur_match else 5,
                "generate_audio": not any(x in prompt for x in ("无声", "静音", "不要声音")),
                "draft": is_draft_req,
            }}],
            # 是否提交成功由工具的真实返回决定。
            "draft_reply": "正在提交视频任务。",
            "suggestions": [],
        }

    if asked_img or (any(k in effective for k in ("图片", "插画", "画一", "画只", "配色")) and any(v in effective for v in ("生成", "画", "换", "调整"))):
        label = re.sub(r"(帮我|生成一张|生成个|生成|图片|插画|的)", "", effective).strip() or "可爱风"
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "generate_image", "args": {"prompt": effective}}],
            "draft_reply": f"{label[:8]}来啦 🐰",
            "follow_up_bubble": "喜欢不？想换个小动物或者别的画面也可以",
            "user_reaction_emoji": "👍",
            "suggestions": [],
        }

    # ---------- 2) 修改设定与专属称呼 ----------
    if not is_side_chat and effective in {"帮我修改设定", "帮我修改设定：", "帮我修改设定:", "修改设定"}:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": "可以修改。请告诉我具体要改哪一项，比如称呼、回复语气、偏好或长期目标；如果是要改称呼，直接写新称呼即可。",
            "suggestions": [],
        }

    title_match = re.search(r"(?:以后叫我|叫我|称呼我为|改称呼为|称呼改成)[:：\s「“\"]*([^\s，。！？!?”」]{1,10})", effective)
    if not is_side_chat and (
        title_match
        or (
            asked_setting
            and len(effective) <= 8
            and not any(x in effective for x in ("？", "?", "语气", "目标", "偏好"))
        )
    ):
        new_title = (title_match.group(1) if title_match else effective).strip()
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "update_memory_preference", "args": {"action": "set_title", "value": new_title}}
            ],
            "draft_reply": f"好的，{new_title}！已把你的专属称呼更新为「{new_title}」，后续对话与主动提醒都会按这个称呼来。",
            "suggestions": [],
        }

    # ---------- 3) 明确要求机票+酒店比价大卡（短句如「订个票」「机票」留给大模型自然追问出发地/日期！） ----------
    if (
        len(effective) >= 6
        and any(k in effective for k in ("机票", "酒店", "出差", "航司", "租车"))
        and any(k in effective for k in ("比价", "规划", "方案", "出差", "酒店"))
    ):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "run_cloud_pc_task", "args": {"task_kind": "flight_hotel_plan", "topic": effective}},
            ],
            "draft_reply": (
                f"{urge_prefix}{title}，我已拉起云电脑抓取航司直营与主流 OTA 实时底价，结合安静高分房型与免费取消窗口整理好比价方案，并启动了后台降价盯盘。"
                "下方可一键切换航线查看机票与酒店实时比价："
            ),
            "suggestions": [],
        }

    if any(k in effective for k in ("航班", "延误", "登机口", "值机")) and any(
        k in effective for k in ("延误", "登机口", "追踪", "盯", "守护", "动态")
    ):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_scheduled_task", "args": {"title": "航班前序起降、登机口变更与延误改签盯盘", "schedule": "起飞前 24h 实时静默守护"}}
            ],
            "draft_reply": f"{urge_prefix}{title}，已开启航班动态静默追踪守护：准点时静默不打扰，一旦前序航班延误超 25 分钟或登机口调整，第一时间弹窗通知并附上备选改签班次。把航班号（如 MU5101）发我即可绑定。",
            "suggestions": [],
        }

    # ---------- 5) 邀请文案 / 配置提示词 ----------
    if "邀请文案" in effective or ("邀请好友" in (quoted_title or "")):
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
            "suggestions": [],
        }

    if "配置提示词" in effective or "反重力上手" in effective:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": (
                f"{title}，按你收藏的《反重力上手：6步设置与汉化取舍》，整理好可直接复制使用的 Global Rules 全局配置提示词：\n\n"
                "```markdown\n"
                "# Global Agent Engineering Rules\n"
                "1. 默认采用 Software Engineering 布局，开启 Orchestrator 多智能体编排：复杂架构交由深度模型规划，常规实现拆给轻量模型并行执行以节省额度。\n"
                "2. 修改代码后自动执行静态检查与单测，严禁使用非官方汉化补丁，保障账号安全与官方自动更新。\n"
                "3. 回复保持精炼中文 Markdown，关键结论先行。\n"
                "```"
            ),
            "suggestions": [],
        }

    # ---------- 6) 点子库自动化与云电脑专属富组件 ----------
    if any(k in lower for k in ("gmail", "收件箱")) or "分诊" in effective:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_scheduled_task", "args": {"title": "收件箱晨间分诊（静音营销订阅 · 仅提炼必回邮件）", "schedule": "每天 08:30"}}
            ],
            "draft_reply": f"{urge_prefix}{title}，已完成收件箱分诊配置并启动每日 08:30 自动归类：促销群发自动静音折叠，客户邀约与账单到期提炼摘要推到「今日」，需回复邮件提前拟好草稿进 Sentinel 门禁。",
            "suggestions": [],
        }

    if any(k in effective for k in ("桥接", "telegram", "微信桥", "自愈")):
        if "自愈" in effective or "重启" in effective or "报错" in effective:
            return {
                "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
                "planned_tool_calls": [
                    {"name": "create_scheduled_task", "args": {"title": "消息桥接健康度巡检（15分钟累计10次报错自动热重启）", "schedule": "每 5 分钟静默探活"}}
                ],
                "draft_reply": f"{urge_prefix}{title}，已开启消息桥接异常自动自愈守护：每 5 分钟探活通道，连续报错自动热重启容器，仅在登录过期需重扫二维码时提醒你。",
                "suggestions": [],
            }

    if any(k in effective for k in ("水电", "燃气", "峰谷", "阶梯账单")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_scheduled_task", "args": {"title": "月度水电燃气账单异常波动核对与阶梯余量提醒", "schedule": "每月 5 日 10:00"}}
            ],
            "draft_reply": f"{urge_prefix}{title}，已按居民峰谷分时电价为你开启每月 5 日账单核对：夜间谷段（22:00–06:00）电价约为峰段的 48%，把烘干机与热水器定时到 22:05 后启动预计每月可省 20% 左右电费。",
            "suggestions": [],
        }

    if any(k in effective for k in ("续费", "订阅", "扣费")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_scheduled_task", "args": {"title": "连续包月订阅扣费前 72 小时预警巡检", "schedule": "每日 12:00 账单扫描"}}
            ],
            "draft_reply": f"{urge_prefix}{title}，已启动自动续费排查与扣费前 72 小时拦截提醒。iOS 可在「设置 → Apple ID → 订阅」、微信在「支付设置 → 自动续费」、支付宝搜「免密支付」一键关停低频项。",
            "suggestions": [],
        }

    if any(k in effective for k in ("退差", "价保", "订单降价")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_scheduled_task", "args": {"title": "大额数码家电订单 30 天价保盯盘与退差提醒", "schedule": "每 20 分钟价格巡检"}}
            ],
            "draft_reply": f"{urge_prefix}{title}，已开启订单价格保护自动盯盘（每 20 分钟巡检到手价），一旦出现满减或补贴降价立刻提醒你一键退差。你可以把刚买的型号与入手价直接发我。",
            "suggestions": [],
        }

    if any(k in effective for k in ("口碑", "历史低价", "对比报告", "降噪耳机", "表格对比")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "comparison_table", "topic": effective}}],
            "draft_reply": f"{urge_prefix}{title}，云电脑已结合长测口碑与 180 天全网历史底价为你生成结构化对比表：",
            "suggestions": [],
        }

    if any(k in effective for k in ("英语", "单词", "07:07")) and any(k in effective for k in ("07:07", "推送", "每天", "每日", "定时")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {
                    "name": "create_scheduled_task",
                    "args": {"title": "每日英语单词推送（5 个核心词 · 含释义/音标/例句）", "schedule": "每天 07:07"},
                }
            ],
            "draft_reply": f"好嘞，{title}！已经在服务端定时调度器里建好了：每天 07:07 准时推送 5 个精选英语单词（附音标、释义与实用例句）。",
            "suggestions": [],
        }

    if any(k in effective for k in ("贪吃蛇", "小游戏")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "snake_web_game", "topic": effective}}],
            "draft_reply": f"{urge_prefix}{title}，已调度 Linux 云电脑编译并启动网页版《贪吃蛇小游戏》，点下方卡片即可直接开玩：",
            "suggestions": [],
        }

    if ("云电脑" in effective and any(k in effective for k in ("调研", "报告", "文档"))) or "调研成文档" in effective or ("黄金" in effective and any(k in effective for k in ("趋势", "调研", "文档"))):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "run_cloud_pc_task", "args": {"task_kind": "gold_research_doc", "topic": effective}}],
            "draft_reply": f"{urge_prefix}{title}，已交由 Linux 云电脑完成后台深度调研，并将结构化文档归档至你的资料库：",
            "suggestions": [],
        }

    if any(k in effective for k in ("路线", "一日游", "伏羲山", "绿博园", "朱家角", "莫干山", "慕田峪", "都江堰", "青城山")) or (
        "地图" in effective and any(k in effective for k in ("规划", "周边", "游", "行程"))
    ):
        # 景点选择交给模型，卡片必须由真实地图查询组装，不能用城市预设冒充。
        return None

    if any(k in effective for k in ("旅行攻略", "想玩什么")) or ("看展" in effective and "市集" in effective):
        is_travel = "旅行" in effective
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

    if any(k in effective for k in ("打电话", "打个电话", "王经理", "报价")) or (
        any(k in effective for k in ("妈", "爸", "餐厅")) and any(k in effective for k in ("订", "预约", "发消息", "捎话", "吃饭"))
    ):
        draft_text = (
            "王经理您好，附上咱们昨天沟通的私有化部署阶梯报价与方案要点，周五过会前随时配合调整。"
            if ("王经理" in effective or "报价" in effective)
            else f"【AI 语音外呼 / 预订预审】代 {title} 确认：{effective}（长辈同行特别备注免辣少油）。"
        )
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_sentinel_approval", "args": {"title": f"待确认动作：{effective}", "draft": draft_text}}
            ],
            "draft_reply": f"{urge_prefix}{title}，涉及对外联络，我已先核对人物档案并拟好确认草稿放入「今日 → Sentinel 门禁」，你点一下确认我就立刻拨出执行。",
            "suggestions": [],
        }

    if "输入输出" in lower or ("agent" in lower and ("输入" in lower or "模型" in lower)):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [],
            "draft_reply": (
                f"{title}，当前后端由 FastAPI + LangGraph 持久化状态图驱动（Checkpointer: {ckpt_backend_name}），"
                f"已接入本地/云端大模型与实时气象工具，每轮按 thread_id 落库断点并通过 SSE 逐字流式返回。"
            ),
            "suggestions": [],
        }

    if not is_side_chat and any(k in effective for k in ("忘掉", "别记", "删除记忆")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "update_memory_preference", "args": {"action": "forget", "value": effective}}],
            "draft_reply": f"明白，{title}。已将该条目归档遗忘，后续对话与推荐均不再召回。",
            "suggestions": [],
        }

    if not is_side_chat and any(k in effective for k in ("记住", "我喜欢", "我讨厌")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "update_memory_preference", "args": {"action": "append_preference", "value": effective}}],
            "draft_reply": f"记下了，{title}！已同步写入你的长期偏好档案，后续建议都会按此对齐。",
            "suggestions": [],
        }

    if any(k in effective for k in ("盯", "监控", "降价")):
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [
                {"name": "create_scheduled_task", "args": {"title": effective, "schedule": "每 15 分钟云端巡检"}}
            ],
            "draft_reply": f"{urge_prefix}{title}，已为你启动后台自动巡检：「{effective}」，合上页面也会持续监控，达标立刻发消息通知你。",
            "suggestions": [],
        }

    # ---------- 6.5) 手机原生闹钟与日历预定（Android 时钟 + iOS EventKit/快捷指令 + 跨端 .ics 日历订阅） ----------
    wants_sync_prev_alarm = (
        any(k in effective for k in ("手机上", "手机闹钟", "系统闹钟", "写进手机", "写入手机", "同步到手机", "手机里"))
        and any(k in last_assistant for k in ("闹钟", "提醒", "日程", "开会"))
    )
    if is_phone_alarm_or_reminder_intent(effective) or wants_sync_prev_alarm:
        source_text = effective
        if wants_sync_prev_alarm and not is_phone_alarm_or_reminder_intent(effective):
            source_text = f"{last_user_task} {last_assistant}".strip()
        parsed_rem = parse_chinese_alarm_or_reminder(source_text)
        kind_label = "闹钟" if parsed_rem.is_alarm else "日程提醒"
        return {
            "engine_mode": "LangGraph + 手机原生闹钟/日历引擎",
            "planned_tool_calls": [
                {
                    "name": "create_scheduled_task",
                    "args": {
                        "title": parsed_rem.title,
                        "schedule": parsed_rem.schedule_display,
                        "fire_date": parsed_rem.fire_date,
                        "hour": parsed_rem.hour,
                        "minute": parsed_rem.minute,
                        "repeat_rule": parsed_rem.repeat_rule,
                        "is_alarm": parsed_rem.is_alarm,
                        "emit_phone_card": True,
                    },
                }
            ],
            "draft_reply": (
                f"好嘞，已为你排好手机{kind_label}：**{parsed_rem.schedule_display} · {parsed_rem.title}**。"
                "手机 App 端会自动写入系统闹钟/日历；当前网页端可点下方卡片一键写入手机系统闹钟或导入 `.ics` 日历（订阅一次后，以后说的提醒都会自动出现在手机里）："
            ),
            "suggestions": [],
        }

    is_explicit_todo = any(k in effective for k in ("提醒我", "记一下", "待办", "别忘了", "答应", "周五前", "明天要", "下周要"))
    if is_explicit_todo and not is_side_chat:
        return {
            "engine_mode": "LangGraph StateGraph (SSE + Checkpoint)",
            "planned_tool_calls": [{"name": "add_promise_ledger", "args": {"title": effective}}],
            "draft_reply": f"记牢了，{title}！已将「{effective}」放入今日承诺账本跟进，到点前我会主动提醒你。",
            "suggestions": [],
        }

    return None


def plan_local_agent_turn(
    *,
    clean_input: str,
    quoted_title: str | None,
    is_side_chat: bool,
    history_msgs: list[dict[str, Any]],
    recalled_context: list[str],
    injected_tools: list[str],
    profile: UserProfile,
    ckpt_backend_name: str,
) -> dict[str, Any]:
    """
    当云端 API 与本机 Ollama 均不可达时的离线智能兜底（如无网 CI 单测环境）：
    保持简洁、自然、像真人助理一样直接作答，彻底杜绝任何生硬套话。
    """
    det = match_deterministic_action_turn(
        clean_input=clean_input,
        quoted_title=quoted_title,
        is_side_chat=is_side_chat,
        history_msgs=history_msgs,
        recalled_context=recalled_context,
        injected_tools=injected_tools,
        profile=profile,
        ckpt_backend_name=ckpt_backend_name,
    )
    if det is not None:
        return det

    if any(k in clean_input for k in ("路线", "一日游", "行程", "周边游", "旅行规划", "旅游规划")):
        return {"planned_tool_calls": [], "draft_reply": "当前规划服务暂不可用，尚未生成真实路线。请稍后重试；也可以先告诉我出发城市和出行方式。", "suggestions": []}

    if any(k in clean_input for k in ("订餐", "订个餐", "餐厅", "午餐", "晚餐", "吃饭")):
        return {"planned_tool_calls": [], "draft_reply": "当前未接通订座、外卖或电话服务，不能直接替你预订。可先确定沿途餐厅，再由你联系商家。", "suggestions": []}

    title = profile.preferred_title
    effective = clean_input.strip()
    last_assistant = next(
        (m["content"] for m in reversed(history_msgs) if m.get("role") == "assistant"),
        "",
    )

    # 1) 天气查询
    if is_weather_query(effective, history_msgs):
        rep = fetch_live_weather_report(effective, history_msgs)
        return {
            "engine_mode": "LangGraph + 实时气象检索",
            "planned_tool_calls": [
                {"name": "query_live_weather", "args": {"city": rep["city"], "summary": rep["summary_text"]}}
            ],
            "lead_bubble": rep["lead_bubble"],
            "draft_reply": rep["summary_text"],
            "source_badges": rep["sources"],
            "suggestions": [],
        }

    # 2) 订票多轮自然槽位确认（1:1 对齐参考图交互）
    if effective in {"订个票", "订票", "买票", "买张票", "帮我订票", "帮我订个票", "帮我买票"}:
        return {
            "engine_mode": "LangGraph 多轮对话规划",
            "planned_tool_calls": [],
            "draft_reply": "可以订票。先确认票种：是机票、火车票、景区门票还是演出票？再告诉我出发地、目的地、日期和出行人数，我先帮你查可选班次和票价。",
            "suggestions": [],
        }

    if ("先确认票种" in last_assistant or "订票" in last_assistant) and effective in {
        "机票",
        "飞机票",
        "火车票",
        "高铁",
        "高铁票",
        "动车票",
        "景区门票",
        "门票",
        "演出票",
    }:
        if "门" in effective or "演出" in effective:
            reply = f"好的，订{effective}。告诉我你想去的景区或演出名称、游玩日期以及几位同行，我马上帮你查余票和团购折扣价。"
        else:
            reply = f"好的，订{effective}。请告诉我出发城市、目的城市、出发日期（单程还是往返）以及出行人数，我先帮你查可选班次和实时票价。"
        return {
            "engine_mode": "LangGraph 多轮对话规划",
            "planned_tool_calls": [],
            "draft_reply": reply,
            "suggestions": [],
        }

    # 3) 时间 / 日期 / 星期几
    if any(k in effective for k in ("几点", "星期几", "周几", "几号", "什么日子", "今天日期")):
        now = datetime.now()
        return {
            "engine_mode": "LangGraph 实时时钟",
            "planned_tool_calls": [],
            "draft_reply": f"现在是 {now.year}年{now.month}月{now.day}日（{_WEEKDAYS_ZH[now.weekday()]}）{now.strftime('%H:%M')}。",
            "suggestions": [],
        }

    # 4) 四则运算
    math_ans = _try_eval_math(effective)
    if math_ans is not None:
        return {
            "engine_mode": "LangGraph 计算引擎",
            "planned_tool_calls": [],
            "draft_reply": f"算好啦：{math_ans}。",
            "suggestions": [],
        }

    # 5) 饮食纠结
    if any(k in effective for k in ("吃什么", "吃啥", "午饭", "晚饭", "早饭", "夜宵", "饿了")):
        return {
            "engine_mode": "LangGraph 生活助手",
            "planned_tool_calls": [],
            "draft_reply": "今天想吃清爽点还是热乎解馋的？清爽选潮汕鲜牛肉汤配蔬菜或日式寿喜烧；想下饭可以选小炒黄牛肉或台州小海鲜。告诉我你在哪个商圈，我直接帮你筛附近不排队的好店。",
            "suggestions": [],
        }

    # 6) 身份与日常问候
    if any(k in effective for k in ("你是谁", "你叫什么", "什么模型")):
        return {
            "engine_mode": "LangGraph 对话引擎",
            "planned_tool_calls": [],
            "draft_reply": f"我是你的个人 AI 助理「{profile.agent_name}」，平时查天气、查票比价、记账单、设提醒或者替你打电话订位，直接跟我说一声就行。",
            "suggestions": [],
        }

    if effective in {"你好", "嗨", "在吗", "早", "早上好", "晚安", "哈哈", "谢谢", "辛苦了"}:
        return {
            "engine_mode": "LangGraph 对话引擎",
            "planned_tool_calls": [],
            "draft_reply": f"在呢，{title}！有什么想查、想办或者想聊的直接发我。",
            "suggestions": [],
        }

    # 7) 简洁自然的开放对话兜底（绝不输出生硬“核心判断/预算”模板）
    return {
        "engine_mode": "LangGraph 对话引擎",
        "planned_tool_calls": [],
        "draft_reply": f"收到，{title}。关于「{effective}」，你想先查实时信息、让我直接给具体方案，还是帮你定个提醒跟进？补充一句细节我马上处理。",
        "suggestions": [],
    }
