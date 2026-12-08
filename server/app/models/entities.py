from datetime import datetime, timezone
from sqlalchemy import Boolean, DateTime, Integer, String, Text, text
from sqlalchemy.orm import Mapped, Session, mapped_column
from app.core.database import Base


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


class CloudPcTaskRecord(Base):
    __tablename__ = "cloud_pc_tasks"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    session_id: Mapped[str] = mapped_column(String(64), index=True, default="main")
    task_kind: Mapped[str] = mapped_column(String(32))
    topic: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(24), default="queued", index=True)
    execution_mode: Mapped[str] = mapped_column(String(32), default="local_linux")
    stdout: Mapped[str] = mapped_column(Text, default="")
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    artifacts_json: Mapped[str] = mapped_column(Text, default="[]")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)
    finished_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


class UserProfile(Base):
    __tablename__ = "user_profiles"

    id: Mapped[str] = mapped_column(String(64), primary_key=True, default="default_user")
    agent_name: Mapped[str] = mapped_column(String(64), default="小同")
    user_name: Mapped[str] = mapped_column(String(64), default="小周")
    preferred_title: Mapped[str] = mapped_column(String(64), default="小周")
    user_email: Mapped[str] = mapped_column(String(128), default="zhou@samesoul.ai")
    wiki_about: Mapped[str] = mapped_column(
        Text,
        default="上海产品经理，习惯直给结论少废话，正在推进年底换工作与作息调整。",
    )
    thinking_mode: Mapped[str] = mapped_column(String(32), default="balanced")
    last_media_style_hint: Mapped[str] = mapped_column(String(64), default="大女主风")
    intimacy_score: Mapped[int] = mapped_column(Integer, default=820)
    invite_code: Mapped[str] = mapped_column(String(32), default="XT-2400-ZHOU")
    bonus_quota_earned: Mapped[int] = mapped_column(Integer, default=2400)
    morning_brief_schedule: Mapped[str] = mapped_column(String(32), default="每天 08:15")
    evening_brief_schedule: Mapped[str] = mapped_column(String(32), default="每天 22:20")
    health_data_connected: Mapped[bool] = mapped_column(Boolean, default=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class ChatMessageRecord(Base):
    __tablename__ = "chat_messages"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    session_id: Mapped[str] = mapped_column(String(64), index=True, default="main")
    is_user: Mapped[bool] = mapped_column(Boolean, default=False)
    text: Mapped[str] = mapped_column(Text, default="")
    tag: Mapped[str | None] = mapped_column(String(160), nullable=True)
    rich_widget_type: Mapped[str | None] = mapped_column(Text, nullable=True)
    quoted_text: Mapped[str | None] = mapped_column(String(256), nullable=True)
    quoted_emoji: Mapped[str | None] = mapped_column(String(16), nullable=True)
    reaction_emoji: Mapped[str | None] = mapped_column(String(16), nullable=True)
    is_proactive_push: Mapped[bool] = mapped_column(Boolean, default=False)
    feedback_state: Mapped[str | None] = mapped_column(String(32), nullable=True)
    media_id: Mapped[str | None] = mapped_column(String(64), nullable=True)
    source_badges_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    trace_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class MemoryNoteRecord(Base):
    __tablename__ = "memory_notes"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    folder_id: Mapped[str] = mapped_column(String(64), index=True)
    folder_name: Mapped[str] = mapped_column(String(128))
    scope_lock: Mapped[str] = mapped_column(String(128), default="🔒 仅个人主对话可读")
    tense: Mapped[str] = mapped_column(String(16), default="现在")  # '过去' | '现在' | '未来'
    title: Mapped[str] = mapped_column(String(200))
    content: Mapped[str] = mapped_column(Text)
    origin_hint: Mapped[str | None] = mapped_column(String(200), nullable=True)
    embedding_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class ApprovalRecord(Base):
    __tablename__ = "sentinel_approvals"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    title: Mapped[str] = mapped_column(String(240))
    source: Mapped[str] = mapped_column(String(200))
    gate_tag: Mapped[str] = mapped_column(String(120), default="对外动作门禁 · 等你点头")
    draft_preview: Mapped[str | None] = mapped_column(Text, nullable=True)
    resolved: Mapped[bool] = mapped_column(Boolean, default=False)
    resolution_text: Mapped[str | None] = mapped_column(String(240), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class PromiseRecord(Base):
    __tablename__ = "promise_ledger"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    title: Mapped[str] = mapped_column(String(240))
    subtitle: Mapped[str] = mapped_column(String(240))
    is_mine: Mapped[bool] = mapped_column(Boolean, default=True)
    draft_text: Mapped[str | None] = mapped_column(Text, nullable=True)
    done: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class ScheduledTaskRecord(Base):
    __tablename__ = "scheduled_tasks"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    title: Mapped[str] = mapped_column(String(240))
    schedule_cron: Mapped[str] = mapped_column(String(120))
    fire_date: Mapped[str | None] = mapped_column(String(16), nullable=True)
    fire_hour: Mapped[int | None] = mapped_column(Integer, nullable=True)
    fire_minute: Mapped[int | None] = mapped_column(Integer, nullable=True)
    repeat_rule: Mapped[str] = mapped_column(String(24), default="NONE")  # NONE | DAILY | WEEKDAYS | WEEKLY
    is_alarm: Mapped[bool] = mapped_column(Boolean, default=True)
    status_badge: Mapped[str] = mapped_column(String(64), default="定时运行中")
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class RuleRecord(Base):
    __tablename__ = "preference_rules"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    title: Mapped[str] = mapped_column(String(240))
    source: Mapped[str] = mapped_column(String(200))
    category: Mapped[str] = mapped_column(String(32), default="user")  # 'user' | 'dreaming' | 'observing'
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)


class ForYouRecord(Base):
    __tablename__ = "for_you_feed"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    emoji: Mapped[str] = mapped_column(String(16))
    title: Mapped[str] = mapped_column(String(200))
    time_ago: Mapped[str] = mapped_column(String(32), default="1小时前")
    body: Mapped[str] = mapped_column(Text)
    inline_tags_csv: Mapped[str] = mapped_column(String(240), default="")
    illustration_pose: Mapped[str | None] = mapped_column(String(32), nullable=True)
    cta_label: Mapped[str] = mapped_column(String(120))
    cta_draft_prompt: Mapped[str] = mapped_column(String(240))
    feedback_state: Mapped[str | None] = mapped_column(String(32), nullable=True)
    sort_order: Mapped[int] = mapped_column(Integer, default=100)


class GeneratedMediaRecord(Base):
    __tablename__ = "generated_media"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    is_video: Mapped[bool] = mapped_column(Boolean, default=False)
    title: Mapped[str] = mapped_column(String(240))
    prompt: Mapped[str] = mapped_column(Text)
    art_preset: Mapped[str] = mapped_column(String(64), default="cute_trio")
    duration_seconds: Mapped[int] = mapped_column(Integer, default=6)
    network_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)
    last_frame_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)
    task_id: Mapped[str | None] = mapped_column(String(96), nullable=True, index=True)
    ark_task_id: Mapped[str | None] = mapped_column(String(96), nullable=True, index=True)
    status: Mapped[str] = mapped_column(String(32), default="succeeded")  # queued | running | succeeded | failed | expired
    is_draft: Mapped[bool] = mapped_column(Boolean, default=False)
    has_audio: Mapped[bool] = mapped_column(Boolean, default=True)
    ratio: Mapped[str | None] = mapped_column(String(24), nullable=True)
    resolution: Mapped[str | None] = mapped_column(String(24), nullable=True)
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_label: Mapped[str] = mapped_column(String(64), default="刚刚 · 后端生成")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


class VideoGenerationTaskRecord(Base):
    __tablename__ = "video_generation_tasks"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    ark_task_id: Mapped[str | None] = mapped_column(String(96), nullable=True, index=True)
    media_id: Mapped[str | None] = mapped_column(String(64), nullable=True, index=True)
    session_id: Mapped[str] = mapped_column(String(64), default="main")
    model: Mapped[str] = mapped_column(String(96), default="doubao-seedance-2-5-260628")
    task_mode: Mapped[str] = mapped_column(String(32), default="t2v")  # t2v | i2v_first | i2v_first_last | reference | edit | extend | draft | draft_promote
    status: Mapped[str] = mapped_column(String(32), default="queued")  # queued | running | succeeded | failed | expired
    prompt: Mapped[str] = mapped_column(Text, default="")
    request_payload_json: Mapped[str] = mapped_column(Text, default="{}")
    video_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)
    remote_video_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)
    last_frame_url: Mapped[str | None] = mapped_column(String(1024), nullable=True)
    duration: Mapped[int] = mapped_column(Integer, default=5)
    ratio: Mapped[str] = mapped_column(String(24), default="9:16")
    resolution: Mapped[str] = mapped_column(String(24), default="720p")
    output_format: Mapped[str] = mapped_column(String(16), default="mp4")
    generate_audio: Mapped[bool] = mapped_column(Boolean, default=True)
    is_draft: Mapped[bool] = mapped_column(Boolean, default=False)
    draft_source_ark_id: Mapped[str | None] = mapped_column(String(96), nullable=True)
    completion_tokens: Mapped[int] = mapped_column(Integer, default=0)
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utc_now)


def ensure_media_schema_columns(db: Session) -> None:
    """无损幂等补齐已有 SQLite 表 generated_media 的新增 Seedance 字段。"""
    alter_stmts = [
        "ALTER TABLE generated_media ADD COLUMN last_frame_url VARCHAR(1024)",
        "ALTER TABLE generated_media ADD COLUMN task_id VARCHAR(96)",
        "ALTER TABLE generated_media ADD COLUMN ark_task_id VARCHAR(96)",
        "ALTER TABLE generated_media ADD COLUMN status VARCHAR(32) DEFAULT 'succeeded'",
        "ALTER TABLE generated_media ADD COLUMN is_draft BOOLEAN DEFAULT 0",
        "ALTER TABLE generated_media ADD COLUMN has_audio BOOLEAN DEFAULT 1",
        "ALTER TABLE generated_media ADD COLUMN ratio VARCHAR(24)",
        "ALTER TABLE generated_media ADD COLUMN resolution VARCHAR(24)",
        "ALTER TABLE generated_media ADD COLUMN error_message TEXT",
        "ALTER TABLE scheduled_tasks ADD COLUMN fire_date VARCHAR(16)",
        "ALTER TABLE scheduled_tasks ADD COLUMN fire_hour INTEGER",
        "ALTER TABLE scheduled_tasks ADD COLUMN fire_minute INTEGER",
        "ALTER TABLE scheduled_tasks ADD COLUMN repeat_rule VARCHAR(24) DEFAULT 'NONE'",
        "ALTER TABLE scheduled_tasks ADD COLUMN is_alarm BOOLEAN DEFAULT 1",
        "ALTER TABLE memory_notes ADD COLUMN embedding_json TEXT",
        "ALTER TABLE chat_messages ADD COLUMN source_badges_json TEXT",
    ]
    for stmt in alter_stmts:
        try:
            db.execute(text(stmt))
            db.commit()
        except Exception:
            db.rollback()


def seed_default_data(db: Session) -> None:
    ensure_media_schema_columns(db)
    if db.get(UserProfile, "default_user") is not None:
        return

    db.add(UserProfile(id="default_user"))

    db.add_all(
        [
            MemoryNoteRecord(
                id="mn_mom",
                folder_id="mf_people",
                folder_name="人物页",
                scope_lock="🔒 家庭空间与餐食预订",
                tense="现在",
                title="妈妈（家庭核心成员）",
                content="不能吃辣，喜欢清淡本帮菜与安静包厢，晚上 21:30 后不打扰。",
                origin_hint="家庭空间声纹建档",
            ),
            MemoryNoteRecord(
                id="mn_wang",
                folder_id="mf_people",
                folder_name="人物页",
                scope_lock="🔒 商务与邮件工作区",
                tense="现在",
                title="王经理（大客户采购负责人）",
                content="关注私有化部署报价与周五过会材料，偏好微信轻链接与要点式沟通。",
                origin_hint="昨日会议纪要自动沉淀",
            ),
            MemoryNoteRecord(
                id="mn_job",
                folder_id="mf_matters",
                folder_name="事情页",
                scope_lock="🔒 求职空间",
                tense="未来",
                title="周三 10:00 资深 AI 产品经理面试",
                content="重点考察个人 Agent 记忆架构、Sentinel 门禁机制与留存设计。",
                origin_hint="日历同步 + 岗位调研报告",
            ),
            MemoryNoteRecord(
                id="mn_old_job",
                folder_id="mf_matters",
                folder_name="事情页",
                scope_lock="🔒 已归档历史",
                tense="过去",
                title="2024 旧项目上线复盘（过去时态，RAG 自动过滤）",
                content="已完成归档，不再参与当前日常对话召回。",
                origin_hint="历史归档",
            ),
        ]
    )

    db.add_all(
        [
            RuleRecord(title="对外发消息、打电话或买门票前必须先进 Sentinel 门禁确认", source="系统默认底线", category="user"),
            RuleRecord(title="回复先给结论，不要长篇套话", source="偏好记忆", category="user"),
            RuleRecord(title="每晚 23:00 若 HRV 偏低则发送轻柔放下手机提醒", source="Dreaming 夜间演化", category="dreaming"),
        ]
    )

    db.add_all(
        [
            ApprovalRecord(
                id="ap_wang_quote",
                title="发送私有化部署报价草稿给王经理",
                source="来自昨晚会议纪要 · 已预拟 80% 草稿",
                gate_tag="对外发消息门禁 · 等你点头",
                draft_preview="王经理您好，附上昨天沟通的私有化部署阶梯报价明细与架构图，周五过会前随时配合微调。",
            ),
        ]
    )

    db.add_all(
        [
            PromiseRecord(
                id="pr_wang",
                title="给王经理发私有化部署报价方案",
                subtitle="我答应的 · 周五过会前 · 已预拟 80% 草稿",
                is_mine=True,
                draft_text="王经理您好，附上私有化部署方案与报价表，请查收～",
            ),
            PromiseRecord(
                id="pr_interview",
                title="准备周三 10:00 产品经理面试演示链接",
                subtitle="我答应的 · 求职空间跟进中",
                is_mine=True,
            ),
        ]
    )

    db.add_all(
        [
            ScheduledTaskRecord(id="st_morning", title="早间简报主动推送", schedule_cron="每天 08:15"),
            ScheduledTaskRecord(id="st_evening", title="晚间简报与日记归档", schedule_cron="每天 22:20"),
            ScheduledTaskRecord(id="st_flight", title="云端盯盘：上海→深圳低于 600 元机票", schedule_cron="每 15 分钟巡检"),
        ]
    )

    db.add_all(
        [
            ForYouRecord(
                id="fy_weekend",
                emoji="📍",
                title="周末想逛点什么",
                time_ago="1小时前",
                body="看展、逛市集，还是想动手做点东西？跟我说说你偏哪种，下次我按这个帮你挑。",
                cta_label="说说想玩什么",
                cta_draft_prompt="说说想玩什么",
                sort_order=10,
            ),
            ForYouRecord(
                id="fy_antigravity",
                emoji="🤖",
                title="反重力上手：6步设置与汉化取舍",
                time_ago="1小时前",
                body="你收藏的 Antigravity 教程串成上手路径：切软件工程布局、开极速模式、写好全局规则；Neon 动脑、Hydrogen 干活，开 Orchestrator 省额度；手机远程在设置里开启。汉化有分歧：手动补丁可能封号，优先官方渠道。",
                inline_tags_csv="六步设置,手机远程,汉化争议",
                cta_label="帮我写配置提示词",
                cta_draft_prompt="帮我写配置提示词",
                sort_order=20,
            ),
            ForYouRecord(
                id="fy_invite",
                emoji="🎁",
                title="邀请好友获得更多额度",
                time_ago="1小时前",
                body="成功邀请1位好友使用小同App，就能获得2400额度。点上方的头像，在设置里找到邀请入口，把邀请码分享给朋友吧。",
                illustration_pose="gift",
                cta_label="帮我写句邀请文案",
                cta_draft_prompt="帮我写句邀请文案",
                sort_order=30,
            ),
        ]
    )

    db.add_all(
        [
            GeneratedMediaRecord(
                id="med_init_1",
                is_video=False,
                title="治愈水彩 · 垂耳兔、蓝帽小橘猫与松果仓鼠",
                prompt="可爱风治愈手绘水彩：抱胡萝卜的垂耳兔、戴蓝色毛线帽的小橘猫与抱橡果的小仓鼠",
                art_preset="cute_trio",
                duration_seconds=0,
                created_label="今天 10:53 · 对话生成",
            ),
            GeneratedMediaRecord(
                id="med_init_2",
                is_video=True,
                title="古装大女主 · 红金凤冠电影感短片",
                prompt="大女主风，红金刺绣华服与步摇珠翠，电影级光影微距运镜",
                art_preset="empress_heroine",
                duration_seconds=6,
                created_label="今天 10:52 · 对话生成",
            ),
        ]
    )

    db.commit()
