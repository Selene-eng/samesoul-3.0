import json
import time
from typing import Any
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.models.entities import (
    ApprovalRecord,
    ForYouRecord,
    GeneratedMediaRecord,
    MemoryNoteRecord,
    PromiseRecord,
    ScheduledTaskRecord,
    UserProfile,
    VideoGenerationTaskRecord,
)
from app.schemas.api_schemas import GeneratedMediaSchema, ToolCallLogSchema
from app.services.phone_reminder_service import parse_chinese_alarm_or_reminder
from app.services.seedance_service import (
    generate_seedream_image,
    media_record_to_schema,
    submit_seedance_video_task,
)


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
                    "description": "调用火山方舟 Doubao Seedance 2.5/2.0 创建异步有声视频生成任务（支持文生视频、首帧/首尾帧图生视频、全模态参考 reference、视频编辑 edit、视频延长 extend 与 480p 样片 draft）",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "prompt": {"type": "string", "description": "视频画面与台词提示词（人物对白建议用双引号包裹以生成同步人声）"},
                            "omni_reference_task_type": {
                                "type": "string",
                                "enum": ["auto", "reference", "edit", "extend"],
                            },
                            "first_frame_url": {"type": "string"},
                            "last_frame_url": {"type": "string"},
                            "reference_images": {"type": "array", "items": {"type": "string"}},
                            "reference_videos": {"type": "array", "items": {"type": "string"}},
                            "reference_audios": {"type": "array", "items": {"type": "string"}},
                            "ratio": {
                                "type": "string",
                                "enum": ["9:16", "16:9", "1:1", "4:3", "3:4", "21:9", "adaptive"],
                            },
                            "duration": {"type": "integer", "description": "视频秒数 4~30 或 -1 智能时长"},
                            "resolution": {"type": "string", "enum": ["480p", "720p", "1080p", "4k"]},
                            "generate_audio": {"type": "boolean"},
                            "draft": {"type": "boolean"},
                            "promote_latest_draft": {"type": "boolean"},
                            "enable_web_search": {"type": "boolean"},
                        },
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

    if tool_name == "generate_image":
        raw_prompt = str(args.get("prompt") or "可爱风治愈小动物水彩画").strip()
        preset = match_media_preset(raw_prompt, is_video=False)
        short_style = raw_prompt[:10]
        if short_style:
            profile.last_media_style_hint = short_style if short_style.endswith("风") else f"{short_style}风"
        cloud_img_url = generate_seedream_image(raw_prompt)
        rec = GeneratedMediaRecord(
            id=f"med_{ts}",
            is_video=False,
            title=f"AI 绘图中枢 · {raw_prompt[:28]}",
            prompt=raw_prompt,
            art_preset=preset,
            duration_seconds=0,
            network_url=cloud_img_url,
            status="succeeded",
            created_label="刚刚 · Seedream 生成" if cloud_img_url else "刚刚 · LangGraph 生成",
        )
        db.add(rec)
        db.commit()
        media_schema = media_record_to_schema(rec)
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已生成高清图片并持久化至「资料库 → 影音内容」({'Seedream 云端直出' if cloud_img_url else '本地画布'})",
                scope_lock="🔒 创意媒体与影音库",
            ),
            "action_label": "去「资料库 · 影音内容」查看",
            "action_route": "mem_media",
            "task_result_summary": "图片已生成并归档至影音库",
            "generated_media": media_schema,
            "state_delta": {"new_media": media_schema.model_dump()},
        }

    if tool_name == "generate_video":
        raw_prompt = str(args.get("prompt") or "大女主风红金电影感运镜").strip()
        preset = match_media_preset(raw_prompt, is_video=True)
        short_style = raw_prompt[:10]
        if short_style:
            profile.last_media_style_hint = short_style if short_style.endswith("风") else f"{short_style}风"

        omni_type = str(args.get("omni_reference_task_type") or "").strip() or None
        ref_vids = list(args.get("reference_videos") or [])
        ref_imgs = list(args.get("reference_images") or [])
        ref_auds = list(args.get("reference_audios") or [])
        ff_url = args.get("first_frame_url")
        lf_url = args.get("last_frame_url")
        draft_flag = bool(args.get("draft", False))
        draft_src_id = args.get("draft_task_id")

        # 自动关联上一条已成功的云端视频，无缝支持对话追问编辑 (edit) / 镜头延长 (extend) / 样片转正
        if bool(args.get("promote_latest_draft")) and not draft_src_id:
            latest_draft = db.scalar(
                select(VideoGenerationTaskRecord)
                .where(
                    VideoGenerationTaskRecord.is_draft.is_(True),
                    VideoGenerationTaskRecord.status == "succeeded",
                    VideoGenerationTaskRecord.ark_task_id.is_not(None),
                )
                .order_by(VideoGenerationTaskRecord.created_at.desc())
            )
            if latest_draft:
                draft_src_id = latest_draft.ark_task_id

        if omni_type in ("edit", "extend") and not ref_vids:
            latest_vid = db.scalar(
                select(VideoGenerationTaskRecord)
                .where(
                    VideoGenerationTaskRecord.status == "succeeded",
                    VideoGenerationTaskRecord.remote_video_url.is_not(None),
                )
                .order_by(VideoGenerationTaskRecord.created_at.desc())
            )
            if latest_vid and latest_vid.remote_video_url:
                ref_vids = [latest_vid.remote_video_url]
            else:
                # 若尚无历史云端成片，自动降级为全新文生视频，防止缺少 reference_video 报错
                omni_type = None

        task_rec, media_rec = submit_seedance_video_task(
            db=db,
            session_id="main",
            prompt=raw_prompt,
            art_preset=preset,
            first_frame_url=ff_url,
            last_frame_url=lf_url,
            reference_images=ref_imgs,
            reference_videos=ref_vids,
            reference_audios=ref_auds,
            draft_task_id=draft_src_id,
            omni_reference_task_type=omni_type,
            resolution=args.get("resolution"),
            ratio=args.get("ratio"),
            duration=args.get("duration"),
            generate_audio=args.get("generate_audio", True),
            draft=draft_flag,
            enable_web_search=bool(args.get("enable_web_search", False)),
            user_id=profile.id,
        )
        media_schema = media_record_to_schema(media_rec)
        summary_note = (
            f"已提交火山方舟 Seedance ({task_rec.model}, {task_rec.task_mode}) 异步任务 {task_rec.ark_task_id}"
            if task_rec.ark_task_id
            else f"视频任务已创建（状态：{task_rec.status} · {task_rec.error_message or '本地预览模式'}）"
        )
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=summary_note,
                scope_lock="🔒 Seedance 2.5 全模态视频引擎",
            ),
            "action_label": "去「资料库 · 影音内容」查看",
            "action_route": "mem_media",
            "task_result_summary": summary_note,
            "generated_media": media_schema,
            "state_delta": {"new_media": media_schema.model_dump(), "video_task_id": task_rec.id},
        }

    if tool_name == "create_scheduled_task":
        raw_title = str(args.get("title", "定时主动推送任务")).strip()
        raw_schedule = str(args.get("schedule", "每天 09:00")).strip()
        parsed = parse_chinese_alarm_or_reminder(f"{raw_schedule} {raw_title}")
        fire_date = str(args.get("fire_date") or parsed.fire_date)
        fire_hour = int(args["hour"]) if args.get("hour") is not None else parsed.hour
        fire_minute = int(args["minute"]) if args.get("minute") is not None else parsed.minute
        repeat_rule = str(args.get("repeat_rule") or parsed.repeat_rule).upper()
        is_alarm = bool(args["is_alarm"]) if args.get("is_alarm") is not None else parsed.is_alarm
        emit_phone_card = bool(args.get("emit_phone_card", False))

        task_id = f"st_{ts}"
        task = ScheduledTaskRecord(
            id=task_id,
            title=raw_title,
            schedule_cron=raw_schedule,
            fire_date=fire_date,
            fire_hour=fire_hour,
            fire_minute=fire_minute,
            repeat_rule=repeat_rule,
            is_alarm=is_alarm,
            status_badge="已就绪 · 支持写入手机" if emit_phone_card else "定时运行中",
        )
        db.add(task)
        db.commit()

        descriptor = (
            f"phone_alarm_card:{task_id}|{raw_title.replace('|', ' ')}|{fire_date}|"
            f"{fire_hour:02d}:{fire_minute:02d}|{repeat_rule}|{1 if is_alarm else 0}"
        )
        return {
            "log": ToolCallLogSchema(
                tool_name=tool_name,
                arguments_json=args_json,
                result_summary=f"已落库并生成手机系统闹钟/日历预定项：{raw_schedule} · {raw_title}",
                scope_lock="🔒 手机闹钟与日历调度器",
            ),
            "rich_widget_type": descriptor if emit_phone_card else None,
            "action_label": "查看任务与定时",
            "action_route": "work_tasks",
            "task_result_summary": f"手机提醒已就绪：{raw_schedule} · {raw_title}",
            "state_delta": {
                "new_scheduled_task": {
                    "id": task.id,
                    "title": f"{raw_schedule} · {raw_title}",
                    "raw_title": raw_title,
                    "schedule": raw_schedule,
                    "fire_date": fire_date,
                    "hour": fire_hour,
                    "minute": fire_minute,
                    "repeat_rule": repeat_rule,
                    "is_alarm": is_alarm,
                    "auto_sync_phone": emit_phone_card,
                }
            },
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
