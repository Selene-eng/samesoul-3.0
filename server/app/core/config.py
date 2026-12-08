from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict

_SERVER_ROOT = Path(__file__).resolve().parents[2]
_DJH2_BACK = Path("/Users/samesoul/local/Desktop/samesoul2.0/samesoul-djh2/deepseekback")

# 按优先级自动加载 samesoul-djh2 已有环境变量（后加载文件覆盖前加载文件，最后由本工程 .env 覆盖）
_ENV_FILES: list[str] = [
    str(p)
    for p in (
        _DJH2_BACK / ".env",
        _DJH2_BACK / ".env.runtime",
        _DJH2_BACK / ".env.runtime.local",
        _SERVER_ROOT / ".env",
        _SERVER_ROOT / ".env.feishu.local",
    )
    if p.exists()
]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=tuple(_ENV_FILES) if _ENV_FILES else str(_SERVER_ROOT / ".env"),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "Samesoul 3.0 API"
    app_env: str = "development"
    database_url: str = f"sqlite:///{_SERVER_ROOT / 'samesoul3.db'}"
    redis_url: str = "redis://127.0.0.1:6379/0"

    # ===== 1. 沿用 samesoul-djh2 主对话通道（Moonshot Kimi-K3.1-Pro / 百炼 / 方舟多通道智能路由）=====
    samesoul_llm_provider: str = "moonshot"
    samesoul_llm_base_url: str = "https://api.moonshot.cn/v1"
    samesoul_llm_api_key: str = ""
    samesoul_fast_model: str = "kimi-k3.1-pro"
    samesoul_strong_model: str = "kimi-k3.1-pro"
    samesoul_long_context_model: str = "kimi-k3.1-pro"
    samesoul_multimodal_model: str = "kimi-k3.1-pro"
    samesoul_llm_disable_thinking: bool = True
    samesoul_llm_omit_temperature: bool = True
    samesoul_chat_auto_route_enabled: bool = True

    # ===== 2. 阿里云百炼 / DashScope 通道（qwen4-max / qwen-plus / deepseek-v4 / GLM-5.3 / qwen-vl-plus）=====
    dashscope_api_key: str = ""
    samesoul_llm_dashscope_base_url: str = "https://dashscope.aliyuncs.com/compatible-mode/v1"
    samesoul_llm_dashscope_api_key: str = ""
    samesoul_llm_qwen4_base_url: str = "https://cn-beijing.maas.qianwenaiapi.com/compatible-mode/v1"
    samesoul_chat_route_llm_model: str = "qwen-flash"
    samesoul_life_note_interview_model: str = "qwen3.8-max"
    samesoul_embedding_model: str = "text-embedding-v3"

    # ===== 3. 火山方舟 Ark（Doubao-Seed-Evolving + Seedream 5.0 Pro 2K + Seedance 2.5/2.0）=====
    ark_api_key: str = ""
    ark_base_url: str = "https://ark.cn-beijing.volces.com/api/v3"
    public_server_base_url: str = "http://127.0.0.1:8000"
    public_webhook_base_url: str = ""

    # 兼容前端自定义覆盖字段
    llm_base_url: str = ""
    llm_model: str = "auto"
    llm_api_key: str = ""

    # 本机 Ollama 终极离线兜底
    ollama_enabled: bool = True
    ollama_base_url: str = "http://127.0.0.1:11434"
    ollama_model: str = "qwen3.8:latest"

    # Seedream 5.0 Pro 2K 画图（对齐 samesoul-djh2 ArkImageClient）
    samesoul_image_gen_model: str = "doubao-seedream-5-0-pro-260628"
    samesoul_image_gen_size: str = "2K"
    samesoul_image_gen_output_format: str = "jpeg"
    media_image_api_url: str = "https://ark.cn-beijing.volces.com/api/v3/images/generations"
    media_image_model: str = "doubao-seedream-5-0-pro-260628"
    media_image_api_key: str = ""

    # Seedance 2.5 / 2.0 异步有声视频生成
    seedance_model: str = "doubao-seedance-2-5-260628"
    seedance_fallback_models: str = (
        "doubao-seedance-2-5-flash-261115,doubao-seedance-2-0-260128,doubao-seedance-2-0-fast-260128"
    )
    seedance_default_resolution: str = "720p"
    seedance_default_ratio: str = "9:16"
    seedance_default_duration: int = 5
    seedance_default_audio: bool = True
    seedance_default_watermark: bool = True

    # ===== 4. 和风天气专属 Host & 博查联网搜索 =====
    qweather_api_key: str = ""
    qweather_api_host: str = "nm4ewuue5e.re.qweatherapi.com"
    qweather_geo_host: str = "nm4ewuue5e.re.qweatherapi.com"
    bocha_api_key: str = ""

    # 百炼 AutoMCP 与应用运行时 Skills（密钥仅在服务端 .env 中配置）
    aliyun_mcp_enabled: bool = False
    aliyun_mcp_url: str = ""
    aliyun_mcp_api_key: str = ""
    aliyun_mcp_timeout: float = 35.0
    aliyun_mcp_allowed_servers: str = "WebSearch"
    aliyun_amap_enabled: bool = False
    aliyun_amap_server_code: str = "market-cmgjmcp00074909"
    agent_tool_max_rounds: int = 6
    agent_skills_enabled: bool = True
    agent_skills_dir: str = str(_SERVER_ROOT / "skills")

    # 本机个人素材和旧版语音服务。授权仅存在后端，不下发到客户端。
    personal_asset_store_dir: str = str(_SERVER_ROOT / "private_assets")
    legacy_voice_base_url: str = ""
    legacy_voice_token: str = ""

    # 云电脑仅执行隔离 Linux 任务；不会把宿主目录、密钥或 Docker socket 传入容器。
    cloud_pc_enabled: bool = False
    cloud_pc_image: str = "python:3.12-alpine"
    cloud_pc_docker_host: str = ""
    cloud_pc_timeout_seconds: int = 25
    cloud_pc_store_dir: str = str(_SERVER_ROOT / "cloud_pc_store")

    # 飞书个人账号 OAuth；本地凭据文件可在服务运行期间补齐。
    feishu_app_id: str = ""
    feishu_app_secret: str = ""
    feishu_redirect_uri: str = "http://127.0.0.1:8000/v1/connectors/cld_lark/callback"
    feishu_private_dir: str = str(_SERVER_ROOT / ".oauth_private")

    @property
    def resolved_dashscope_key(self) -> str:
        return (self.samesoul_llm_dashscope_api_key or self.dashscope_api_key).strip()

    @property
    def resolved_database_url(self) -> str:
        if self.database_url.startswith("sqlite:///./"):
            rel = self.database_url[len("sqlite:///./") :]
            return f"sqlite:///{_SERVER_ROOT / rel}"
        # 防止从 samesoul-djh2 的 .env 意外读入 jdbc:mysql:// 串，强制保持本工程 SQLAlchemy 格式
        if self.database_url.startswith("jdbc:"):
            return f"sqlite:///{_SERVER_ROOT / 'samesoul3.db'}"
        return self.database_url

    @property
    def media_store_dir(self) -> Path:
        p = _SERVER_ROOT / "media_store"
        (p / "videos").mkdir(parents=True, exist_ok=True)
        (p / "frames").mkdir(parents=True, exist_ok=True)
        (p / "images").mkdir(parents=True, exist_ok=True)
        return p


settings = Settings()
