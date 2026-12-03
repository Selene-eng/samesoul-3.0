from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict

_SERVER_ROOT = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=str(_SERVER_ROOT / ".env"), env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Samesoul 3.0 API"
    app_env: str = "development"
    database_url: str = f"sqlite:///{_SERVER_ROOT / 'samesoul3.db'}"
    redis_url: str = "redis://127.0.0.1:6379/0"

    # 云端大模型（配置 LLM_API_KEY 后优先走云端网关）
    llm_base_url: str = "https://ark.cn-beijing.volces.com/api/v3/chat/completions"
    llm_model: str = "doubao-1-5-pro-32k-250115"
    llm_api_key: str = ""

    # 本地真实大模型直连（默认自动接入本机 Ollama 运行的 qwen3.8:latest，无需 API Key）
    ollama_enabled: bool = True
    ollama_base_url: str = "http://127.0.0.1:11434"
    ollama_model: str = "qwen3.8:latest"

    media_image_api_url: str = ""
    media_image_api_key: str = ""


settings = Settings()
