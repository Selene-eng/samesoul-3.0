from typing import Any
from pydantic import BaseModel, Field


class ToolCallLogSchema(BaseModel):
    tool_name: str
    arguments_json: str
    result_summary: str
    scope_lock: str


class AgentTurnTraceSchema(BaseModel):
    engine_mode: str
    checkpoint_id: str | None = None
    checkpointer_backend: str | None = None
    user_instruction: str
    history_turn_count: int
    history_preview: list[str]
    injected_tools: list[str]
    recalled_context_items: list[str]
    active_preference_memory: list[str]
    tool_calls: list[ToolCallLogSchema]
    task_result_summary: str | None = None
    follow_up_suggestions: list[str] = Field(default_factory=list)
    assembled_payload_preview: str


class GeneratedMediaSchema(BaseModel):
    id: str
    is_video: bool
    title: str
    prompt: str
    art_preset: str
    created_time: str
    duration_seconds: int = 6
    network_url: str | None = None
    last_frame_url: str | None = None
    task_id: str | None = None
    ark_task_id: str | None = None
    status: str = "succeeded"
    is_draft: bool = False
    has_audio: bool = True
    ratio: str | None = None
    resolution: str | None = None
    error_message: str | None = None


class VideoTaskCreateRequest(BaseModel):
    session_id: str = "main"
    prompt: str = ""
    model: str | None = None
    first_frame_url: str | None = None
    last_frame_url: str | None = None
    reference_images: list[str] = Field(default_factory=list)
    reference_videos: list[str] = Field(default_factory=list)
    reference_audios: list[str] = Field(default_factory=list)
    draft_task_id: str | None = None
    omni_reference_task_type: str | None = None  # auto | reference | edit | extend
    resolution: str = "720p"
    ratio: str = "9:16"
    duration: int = 5
    generate_audio: bool = True
    watermark: bool = False
    output_format: str = "mp4"
    return_last_frame: bool = True
    draft: bool = False
    enable_web_search: bool = False
    priority: int = 0


class VideoTaskPromoteDraftRequest(BaseModel):
    resolution: str = "720p"
    output_format: str = "mp4"
    watermark: bool = False


class VideoTaskResponseSchema(BaseModel):
    task_id: str
    ark_task_id: str | None = None
    media_id: str | None = None
    model: str
    task_mode: str
    status: str
    prompt: str
    video_url: str | None = None
    last_frame_url: str | None = None
    duration: int = 5
    ratio: str = "9:16"
    resolution: str = "720p"
    output_format: str = "mp4"
    generate_audio: bool = True
    is_draft: bool = False
    completion_tokens: int = 0
    error_message: str | None = None


class ChatTurnRequest(BaseModel):
    session_id: str = "main"
    user_text: str
    is_side_chat: bool = False
    disabled_skill_ids: list[str] = Field(default_factory=list, max_length=100)
    quoted_title: str | None = None
    quoted_emoji: str | None = None
    quoted_context: str | None = None
    # 可选：客户端自定义网关覆盖（不填则使用服务端 .env 配置）
    llm_base_url: str | None = None
    llm_model: str | None = None
    llm_api_key: str | None = None


class ChatTurnResponse(BaseModel):
    reply_text: str
    tag: str
    trace: AgentTurnTraceSchema
    rich_widget_type: str | None = None
    action_label: str | None = None
    action_route: str | None = None
    generated_media: GeneratedMediaSchema | None = None
    lead_bubble_text: str | None = None
    source_badges: list[str] = Field(default_factory=list)
    follow_up_bubble_text: str | None = None
    user_reaction_emoji: str | None = None
    updated_preferred_title: str | None = None
    state_deltas: dict[str, Any] = Field(default_factory=dict)


class ApprovalResolveRequest(BaseModel):
    approved: bool
    note: str | None = None


class MemoryNoteCreateRequest(BaseModel):
    folder_id: str = "mf_about"
    folder_name: str = "关于我"
    title: str
    content: str
    scope_lock: str = "🔒 仅个人主对话可读"
    tense: str = "现在"


class MemoryNoteUpdateRequest(BaseModel):
    title: str | None = None
    content: str | None = None
    tense: str | None = None


class ForYouFeedbackRequest(BaseModel):
    is_like: bool


class ProfileUpdateRequest(BaseModel):
    agent_name: str | None = None
    preferred_title: str | None = None
    wiki_about: str | None = None
    thinking_mode: str | None = None
    morning_brief_schedule: str | None = None
    evening_brief_schedule: str | None = None
