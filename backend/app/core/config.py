from functools import lru_cache
from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict

_BACKEND_ENV_FILE = str(Path(__file__).resolve().parents[2] / ".env")


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=_BACKEND_ENV_FILE,
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "QuickBill API"
    app_env: str = "development"
    debug: bool = False

    # Default local SQLite fallback for offline dev/testing; override with Supabase PostgreSQL URL
    database_url: str = "sqlite:///./quickbill_backend.db"

    supabase_url: str = "https://biyrqslrhftixaiumwvq.supabase.co"
    supabase_anon_key: str = ""
    supabase_service_role_key: str = ""
    supabase_jwt_secret: str = ""
    supabase_storage_bucket_pdfs: str = "quickbill-pdfs"
    supabase_storage_bucket_archives: str = "quickbill-archives"

    max_pdf_upload_bytes: int = 15 * 1024 * 1024  # 15 MB
    default_cloud_quota_bytes: int = 500 * 1024 * 1024  # 500 MB
    local_storage_fallback_dir: str = "./local_cloud_storage"
    rate_limit_per_minute: int = 120
    cors_origins: list[str] = ["*"]


@lru_cache
def get_settings() -> Settings:
    return Settings()
