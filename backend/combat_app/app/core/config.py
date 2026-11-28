from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from functools import lru_cache
from typing import List


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", case_sensitive=True)

    # --- App ---
    APP_NAME: str = "Combat Sports Network"
    APP_VERSION: str = "1.0.0"
    DEBUG: bool = False

    # --- Database ---
    DATABASE_URL: str

    @field_validator("DATABASE_URL")
    @classmethod
    def _normalize_database_url(cls, v: str) -> str:
        """Hosting providers hand out `postgres://` / `postgresql://` URLs
        (often with `?sslmode=require`); this app needs the asyncpg driver
        and asyncpg spells that option `ssl`. SQLite URLs pass untouched."""
        if v.startswith("postgres://"):
            v = "postgresql+asyncpg://" + v[len("postgres://"):]
        elif v.startswith("postgresql://"):
            v = "postgresql+asyncpg://" + v[len("postgresql://"):]
        if v.startswith("postgresql+asyncpg://"):
            v = v.replace("sslmode=", "ssl=")
            for junk in ("&channel_binding=require", "channel_binding=require&", "?channel_binding=require"):
                v = v.replace(junk, "?" if junk.startswith("?") and "&" in v else "")
        return v

    # --- JWT ---
    SECRET_KEY: str
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    # --- OAuth2 (Google) ---
    GOOGLE_CLIENT_ID: str = ""
    GOOGLE_CLIENT_SECRET: str = ""

    # --- CORS ---
    ALLOWED_ORIGINS: List[str] = ["http://localhost:3000"]

    # --- Files ---
    MAX_FILE_SIZE_MB: int = 50
    UPLOAD_DIR: str = "uploads"

    # --- Cloudinary ---
    CLOUDINARY_CLOUD_NAME: str = ""
    CLOUDINARY_API_KEY: str = ""
    CLOUDINARY_API_SECRET: str = ""

    # --- Redis ---
    REDIS_URL: str = "redis://localhost:6379"

    # --- AI Coach (v8) ---
    # Empty default so the app still boots without it — the /ai-coach/chat
    # endpoint raises a clear 503 instead of a crash if it's missing.
    # Abstracted behind app/services/gemini_service.py: this is the only
    # place a future provider switch (Claude/OpenAI/Ollama) would touch.
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-2.5-flash"

    # --- Push Notifications / FCM (v10) ---
    # Contents (not path) of a Firebase service-account JSON key. Empty
    # default so the app still boots without it — app/services/fcm_service.py
    # raises a clear RuntimeError instead, and notification_service catches
    # that so notifications still get created in the DB even with push
    # unconfigured (see app/services/notification_service.py docstring).
    FIREBASE_CREDENTIALS_JSON: str = ""


@lru_cache()
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
