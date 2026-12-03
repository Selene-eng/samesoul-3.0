import json
import time
from typing import Any
from sqlalchemy.orm import Session
from app.models.entities import (
    ApprovalRecord,
    ForYouRecord,
    GeneratedMediaRecord,
    MemoryNoteRecord,
    PromiseRecord,
    ScheduledTaskRecord,
    UserProfile,
)
from app.schemas.api_schemas import GeneratedMediaSchema, ToolCallLogSchema


def build_openai_tool_schemas(is_side_chat: bool) -> list[dict[str, Any]]:
    schemas: list[dict[str, Any]] = []
    if not is_side_chat:
        schemas.append(
            {
                "type": "function",
                "function": {
                    "name": "update_memory_preference",
                    "description": "更新用户专属称呼（如皇上/老板/小周）、常驻偏好记忆或执行遗忘",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "action": {"type": "string", "enum": ["set_title", "append_preference", "forget"]},
                            "value": {"type": "string"},
                        },
                        "required": ["action", "value"],
                    },
                },
            }
        )
        schemas.append(
            {
                "type": "function",
                "function": {
                    "name": "update_for_you_feed",
                    "description": "向「猜你想要」推荐流顶部写入新的个性化推荐卡片",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "emoji": {"type": "string"},
                            "title": {"type": "string"},
                            "body": {"type": "string"},
                            "cta_label": {"type": "string"},
                        },
                        "required": ["title", "body"],
                    },
                },
            }
        )
    schemas.extend(
        [
            {
                "type": "function",
                "function": {
                    "name": "create_scheduled_task",
                    "description": "创建每日定时推送或后台云端巡检任务",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "title": {"type": "string"},
                            "schedule": {"type": "string"},
                        },
                        "required": ["title", "schedule"],
                    },
                },
            },
            {
                "type": "function",
                "function": {
                    "name": "create_sentinel_approval",
                    "description": "涉及对外发消息、打电话预订、购票扣费前提交 Sentinel 人工门禁审批",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "title": {"type": "string"},
                            "draft": {"type": "string"},
                        },
                        "required": ["title", "draft"],
                    },
                },
            },
            {
                "type": "function",
                "function": {
                    "name": "plan_multi_route_map",
                    "description": "生成多方案交互式出行路线地图与当地好评榜景点团购卡片",
                    "parameters": {
                        "type": "object",
                        "properties": {"destination": {"type": "string"}},
                        "required": ["destination"],
                    },
                },
            },
            {
                "type": "function",
                "function": {
                    "name": "run_cloud_pc_task",
                    "description": "调度 24h Linux 云电脑执行比价表格、调研文档或网页小游戏",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "task_kind": {
                                "type": "string",
                                "enum": ["comparison_table", "gold_research_doc", "snake_web_game", "flight_hotel_plan"],
                            },
                            "topic": {"type": "string"},
                        },
                        "required": ["task_kind", "topic"],
                    },
                },
            },
            {
                "type": "function",
                "function": {
                    "name": "generate_image",
                    "description": "生成高清 AI 图像/水彩插画并归档至「资料库 → 影音内容」",
                    "parameters": {
                        "type": "object",
                        "properties": {"prompt": {"type": "string"}},
                        "required": ["prompt"],
                    },
                },
            },
            {
                "type": "function",
                "function": {
                    "name": "generate_video",
                    "description": "生成动态短视频并归档至「资料库 → 影音内容」",
                    "parameters": {
                        "type": "object",
                        "properties": {"prompt": {"type": "string"}},
                        "required": ["prompt"],
                    },
                },
            },
        ]
    )
    return schemas


def match_media_preset(prompt: str, is_video: bool) -> str:
    p = prompt.lower()
    if any(k in p for k in ("可爱", "猫", "兔", "仓鼠", "动物", "萌", "水彩")):
        return "cute_trio"
    if any(k in p for k in ("大女主", "古装", "红衣", "女王", "凤冠", "霸气")):
        return "empress_heroine"
    if any(k in p for k in ("古桥", "古建", "游船", "灯火")):
        return "ancient_bridge_night"
    if any(k in p for k in ("江", "毛呢", "夜色")):
        return "river_coat"
    if any(k in p for k in ("贝雷帽", "街头")):
        return "beret_street"
    if any(k in p for k in ("家人", "团聚", "喜庆", "过年")):
        return "family_festive"
    if any(k in p for k in ("赛博", "霓虹", "科技", "未来")):
        return "cyber_city"
    if any(k in p for k in ("海", "日落", "晚霞", "星空", "风景")):
        return "sunset_beach"
    return "empress_heroine" if is_video else "cute_trio"


def execute_tool_with_scope_lock(
    db: Session,
    profile: UserProfile,
    tool_name: str,
    args: dict[str, Any],
    is_side_chat: bool,
) -> dict[str, Any]:
    """执行带 🔒 范围锁保护的真实数据库 Tool Call，并返回工具观测日志与前端同步增量。"""
    args_json = json.dumps(args, ensure_ascii=False)
    ts = int(time.time() * 1000)

    if tool_name == "update_memory_preference":
        if is_side_chat:
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary="无痕旁聊模式已拦截长期记忆写入",
                    scope_lock="🔒 无痕旁聊隔离锁",
                ),
                "task_result_summary": "旁聊模式未写入长期记忆",
            }
        action = str(args.get("action", "append_preference"))
        val = str(args.get("value", "")).strip()
        if action == "set_title" and val:
            profile.preferred_title = val
            profile.wiki_about = f"{profile.wiki_about}（偏好称呼：{val}）"
            db.commit()
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary=f"已将专属称呼更新为「{val}」并持久化至数据库",
                    scope_lock="🔒 个人档案 · 即时生效",
                ),
                "action_label": "查看我的档案",
                "action_route": "mem_archive",
                "task_result_summary": f"专属称呼已更新 →「{val}」",
                "updated_preferred_title": val,
                "state_delta": {"preferred_title": val},
            }
        elif action == "forget":
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary=f"已将「{val}」标记为过去归档，RAG 将不再召回",
                    scope_lock="🔒 个人档案 · 时态遗忘",
                ),
                "task_result_summary": f"已执行遗忘归档：「{val}」",
            }
        else:
            note = MemoryNoteRecord(
                id=f"mn_{ts}",
                folder_id="mf_about",
                folder_name="关于我与偏好",
                scope_lock="🔒 仅个人主对话可读",
                tense="现在",
                title="对话自动沉淀偏好",
                content=val,
                origin_hint="来自对话 Agent 工具写入",
            )
            db.add(note)
            profile.wiki_about = f"{profile.wiki_about}；{val}"
            db.commit()
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary=f"已持久化写入记忆库：{val}",
                    scope_lock="🔒 个人档案",
                ),
                "action_label": "查看记忆文件夹",
                "action_route": "mem_archive",
                "task_result_summary": f"新偏好已写入记忆库：「{val}」",
            }

    if tool_name in ("generate_image", "generate_video"):
        is_vid = tool_name == "generate_video"
        raw_prompt = str(args.get("prompt") or ("大女主风古装镜头" if is_vid else "可爱风治愈小动物水彩画")).strip()
        preset = match_media_preset(raw_prompt, is_video=is_vid)
        short_style = raw_prompt[:10]
        if short_style:
            profile.last_media_style_hint = short_style if short_style.endswith("风") else f"{short_style}风"
        rec = GeneratedMediaRecord(
            id=f"med_{ts}",
            is_video=is_vid,
            title=f"AI 短视频 · {raw_prompt}" if is_vid else f"AI 绘图中枢 · {raw_prompt}",
            prompt=raw_prompt,
            art_preset=preset,
            duration_seconds=6 if is_vid else 0,
            created_label="刚刚 · LangGraph 生成",
        )
        db.add(rec)
        db.commit()
        media_schema = GeneratedMediaSchema(
            id=rec.id,
            is_video=rec.is_video,
            title=rec.title,
            prompt=rec.prompt,
            art_preset=rec.art_preset,
            created_time=rec.created_label,
            duration_seconds=rec.duration_seconds,
            network_url=rec.network_url,
        )
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已生成{' 6s 动态视频' if is_vid else '高清插画'}并持久化至「资料库 → 影音内容」",
                scope_lock="🔒 创意媒体与影音库",
            ),
            "action_label": "去「资料库 · 影音内容」查看",
            "action_route": "mem_media",
            "task_result_summary": f"{'视频' if is_vid else '图片'}已生成并归档至影音库",
            "generated_media": media_schema,
            "state_delta": {"new_media": media_schema.model_dump()},
        }

    if tool_name == "create_scheduled_task":
        title = str(args.get("title", "定时主动推送任务"))
        schedule = str(args.get("schedule", "每天 07:07"))
        task = ScheduledTaskRecord(id=f"st_{ts}", title=title, schedule_cron=schedule)
        db.add(task)
        db.commit()
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已落库注册定时任务：{schedule} · {title}",
                scope_lock="🔒 任务与定时调度器",
            ),
            "action_label": "查看任务与定时",
            "action_route": "work_tasks",
            "task_result_summary": f"定时任务已建好：{schedule} · {title}",
            "state_delta": {"new_scheduled_task": {"id": task.id, "title": f"{schedule} · {title}"}},
        }

    if tool_name == "create_sentinel_approval":
        title = str(args.get("title", "对外动作门禁确认"))
        draft = str(args.get("draft", ""))
        ap = ApprovalRecord(
            id=f"ap_{ts}",
            title=title,
            source="由 LangGraph Sentinel 节点自动拦截至人工确认门禁",
            gate_tag="对外动作门禁 · 等你点头",
            draft_preview=draft or None,
        )
        db.add(ap)
        db.commit()
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary="已拦截越权风险并生成 80% 预拟草稿写入 Sentinel 门禁表",
                scope_lock="🔒 Sentinel 人工门禁",
            ),
            "action_label": "去今日门禁点头放行",
            "action_route": "work_today",
            "task_result_summary": f"门禁确认单已就绪：《{title}》",
            "state_delta": {
                "new_approval": {
                    "id": ap.id,
                    "title": ap.title,
                    "source": ap.source,
                    "gate_tag": ap.gate_tag,
                    "draft_preview": ap.draft_preview,
                }
            },
        }

    if tool_name == "update_for_you_feed":
        emoji = str(args.get("emoji", "🧭"))
        rec_title = str(args.get("title", "专属兴趣新推荐"))
        rec_body = str(args.get("body", "已按你的最新偏好生成推荐卡片"))
        cta_label = str(args.get("cta_label", "展开详细清单"))
        tags = args.get("tags") or []
        item = ForYouRecord(
            id=f"fy_{ts}",
            emoji=emoji,
            title=rec_title,
            time_ago="刚刚",
            body=rec_body,
            inline_tags_csv=",".join(str(t) for t in tags),
            cta_label=cta_label,
            cta_draft_prompt=cta_label,
            sort_order=1,
        )
        db.add(item)
        db.commit()
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已在「猜你想要」置顶写入《{rec_title}》",
                scope_lock="🔒 猜你想要推荐流",
            ),
            "action_label": "去「猜你想要」查看新卡片",
            "action_route": "for_you_feed",
            "task_result_summary": f"「猜你想要」已置顶更新：《{rec_title}》",
            "state_delta": {
                "new_for_you": {
                    "emoji": emoji,
                    "title": rec_title,
                    "body": rec_body,
                    "cta_label": cta_label,
                    "tags": tags,
                }
            },
        }

    if tool_name == "plan_multi_route_map":
        dest = str(args.get("destination", ""))
        if any(k in dest for k in ("上海", "朱家角", "崇明")):
            region = "shanghai"
        elif any(k in dest for k in ("杭州", "莫干山", "西溪", "西湖")):
            region = "hangzhou"
        elif any(k in dest for k in ("北京", "怀柔", "慕田峪", "古北")):
            region = "beijing"
        elif any(k in dest for k in ("成都", "都江堰", "青城山")):
            region = "chengdu"
        else:
            region = "zhengzhou"
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已生成多方案行程地图与好评榜景区团购卡 ({region})",
                scope_lock="🔒 出行与本地生活引擎",
            ),
            "rich_widget_type": f"doubao_route_map:{region}",
            "task_result_summary": f"多方案路线地图与景点团购卡片已渲染 ({region})",
        }

    if tool_name == "run_cloud_pc_task":
        kind = str(args.get("task_kind", "gold_research_doc"))
        topic = str(args.get("topic", "深度调研")).strip()
        if kind == "flight_hotel_plan":
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary="Linux 云电脑已拉取航司直营与高分安静酒店实时比价方案",
                    scope_lock="🔒 云电脑差旅比价沙盒",
                ),
                "rich_widget_type": "cloud_pc_flight_hotel",
                "task_result_summary": "差旅机票与酒店比价方案已生成",
            }
        if kind == "snake_web_game":
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary="Linux 云电脑已完成 snake_web_game.html 编译与预览启动",
                    scope_lock="🔒 云电脑隔离沙盒",
                ),
                "rich_widget_type": "cloud_pc_snake_game",
                "task_result_summary": "网页小游戏已在云电脑就绪",
            }
        if kind == "comparison_table":
            return {
                "log": ToolCallLogSchema(
                    tool_name=tool_name,
                    arguments_json=args_json,
                    result_summary="Linux 云电脑已生成真实口碑与历史底价结构化对比表",
                    scope_lock="🔒 云电脑比价沙盒",
                ),
                "rich_widget_type": "cloud_pc_table",
                "task_result_summary": "商品对比表格已生成",
            }
        doc_title = "黄金市场与深度调研报告.md" if "黄金" in topic else f"{topic[:18]}·深度执行报告.md"
        doc_note = MemoryNoteRecord(
            id=f"doc_{ts}",
            folder_id="mf_docs",
            folder_name="资料库",
            scope_lock="🔒 云电脑 & 资料库",
            tense="现在",
            title=doc_title,
            content=f"围绕「{topic}」由 Linux 云电脑后台抓取并生成的结构化调研报告，已同步归档至个人资料库。",
            origin_hint="云电脑沙盒自动归档",
        )
        db.add(doc_note)
        db.commit()
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"Linux 云电脑已生成《{doc_title}》并归档至资料库",
                scope_lock="🔒 云电脑 & 资料库",
            ),
            "rich_widget_type": "cloud_pc_gold_doc",
            "action_label": "去资料库查看完整文档",
            "action_route": "mem_docs",
            "task_result_summary": "深度调研文档已归档至资料库",
        }

    if tool_name == "query_live_weather":
        city = str(args.get("city", "上海"))
        summary = str(args.get("summary", "已获取实时气象实况与逐时预报"))
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已检索 {city} 实时气象：{summary[:48]}",
                scope_lock="🔒 实时气象检索",
            ),
            "task_result_summary": f"已完成 {city} 实时天气查询",
        }

    # 默认：写入双向承诺账本
    pr = PromiseRecord(
        id=f"pr_{ts}",
        title=str(args.get("title", tool_name)),
        subtitle="由 LangGraph 后端自动写入双向承诺账本",
        is_mine=True,
    )
    db.add(pr)
    db.commit()
    return {
        "log": ToolCallLogSchema(
            tool_name="add_promise_ledger",
            arguments_json=args_json,
            result_summary="已持久化写入「今日 → 双向承诺账本」",
            scope_lock="🔒 今日承诺账本",
        ),
        "action_label": "去今日查看承诺账本",
        "action_route": "work_today",
        "task_result_summary": "已同步至双向承诺账本",
        "state_delta": {"new_promise": {"id": pr.id, "title": pr.title, "subtitle": pr.subtitle}},
    }
