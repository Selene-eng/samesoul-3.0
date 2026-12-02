from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Samesoul 3.0 API"
    app_env: str = "development"
    database_url: str = "sqlite:///./samesoul3.db"
    redis_url: str = "redis://127.0.0.1:6379/0"

    llm_base_url: str = "https://ark.cn-beijing.volces.com/api/v3/chat/completions"
    llm_model: str = "doubao-1-5-pro-32k-250115"
    llm_api_key: str = ""

    media_image_api_url: str = ""
    media_image_api_key: str = ""


settings = Settings()
