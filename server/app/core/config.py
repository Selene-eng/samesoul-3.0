from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict

_SERVER_ROOT = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=str(_SERVER_ROOT / ".env"), env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Samesoul 3.0 API"
    app_env: str = "development"
    database_url: str = f"sqlite:///{_SERVER_ROOT / 'samesoul3.db'}"
    redis_url: str = "redis://127.0.0.1:6379/0"

    # 火山方舟统一密钥与网关
    ark_api_key: str = ""
    ark_base_url: str = "https://ark.cn-beijing.volces.com/api/v3"
    public_server_base_url: str = "http://127.0.0.1:8000"
    public_webhook_base_url: str = ""

    # 云端大模型（配置 LLM_API_KEY 或 ARK_API_KEY 后优先走云端网关）
    llm_base_url: str = "https://ark.cn-beijing.volces.com/api/v3/chat/completions"
    llm_model: str = "doubao-seed-2-1-pro-260915"
    llm_api_key: str = ""

    # 本地真实大模型兜底（本机 Ollama qwen3.8:latest）
    ollama_enabled: bool = True
    ollama_base_url: str = "http://127.0.0.1:11434"
    ollama_model: str = "qwen3.8:latest"

    # Seedance 2.5 / 2.0 异步有声视频生成
    seedance_model: str = "doubao-seedance-2-5-260628"
    seedance_fallback_models: str = (
        "doubao-seedance-2-5-flash-261115,doubao-seedance-2-0-260128,doubao-seedance-2-0-fast-260128"
    )
    seedance_default_resolution: str = "720p"
    seedance_default_ratio: str = "9:16"
    seedance_default_duration: int = 5
    seedance_default_audio: bool = True
    seedance_default_watermark: bool = False

    # Seedream 实时绘图
    media_image_api_url: str = "https://ark.cn-beijing.volces.com/api/v3/images/generations"
    media_image_model: str = "doubao-seedream-5-0-flash-260915"
    media_image_api_key: str = ""

    @property
    def resolved_database_url(self) -> str:
        if self.database_url.startswith("sqlite:///./"):
            rel = self.database_url[len("sqlite:///./") :]
            return f"sqlite:///{_SERVER_ROOT / rel}"
        return self.database_url

    @property
    def media_store_dir(self) -> Path:
        p = _SERVER_ROOT / "media_store"
        (p / "videos").mkdir(parents=True, exist_ok=True)
        (p / "frames").mkdir(parents=True, exist_ok=True)
        (p / "images").mkdir(parents=True, exist_ok=True)
        return p


settings = Settings()
