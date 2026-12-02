from __future__ import annotations

import json
from functools import lru_cache

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file='.env',
        env_file_encoding='utf-8',
        extra='ignore',
    )

    app_name: str = Field(default='Tracker AI Backend', alias='APP_NAME')
    app_env: str = Field(default='development', alias='APP_ENV')
    app_debug: bool = Field(default=True, alias='APP_DEBUG')
    api_v1_prefix: str = Field(default='/api/v1', alias='API_V1_PREFIX')

    database_url: str = Field(
        default='postgresql+asyncpg://postgres:postgres@localhost:5432/tracker_ai',
        alias='DATABASE_URL',
    )

    auth_mode: str = Field(default='firebase', alias='AUTH_MODE')
    jwt_secret_key: str = Field(default='dev-secret-key-change-me', alias='JWT_SECRET_KEY')
    firebase_project_id: str | None = Field(default=None, alias='FIREBASE_PROJECT_ID')
    firebase_credentials_json: str | None = Field(default=None, alias='FIREBASE_CREDENTIALS_JSON')

    ai_provider: str = Field(default='mock', alias='AI_PROVIDER')
    openai_api_key: str | None = Field(default=None, alias='OPENAI_API_KEY')

    deepseek_api_key: str | None = Field(default=None, alias='DEEPSEEK_API_KEY')
    deepseek_base_url: str = Field(default='https://api.deepseek.com', alias='DEEPSEEK_BASE_URL')
    deepseek_model: str = Field(default='deepseek-chat', alias='DEEPSEEK_MODEL')

    cors_origins: list[str] = Field(default_factory=list, alias='CORS_ORIGINS')

    @field_validator('ai_provider', mode='before')
    @classmethod
    def normalize_ai_provider(cls, value: str | None) -> str:
        return (value or 'mock').strip().lower()

    @field_validator('cors_origins', mode='before')
    @classmethod
    def split_origins(cls, value: str | list[str] | None) -> list[str]:
        if value is None:
            return []

        if isinstance(value, list):
            return value

        value = value.strip()
        if not value:
            return []

        if value.startswith('['):
            try:
                parsed = json.loads(value)
                if isinstance(parsed, list):
                    return [str(item).strip() for item in parsed if str(item).strip()]
            except Exception:
                pass

        return [item.strip() for item in value.split(',') if item.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
