from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker
from ..core.config import get_settings


class Base(DeclarativeBase):
    pass


def normalize_database_url(database_url: str) -> str:
    """Normalize Supabase/Render Postgres URLs to use the installed psycopg2 driver."""
    for prefix in ("postgres://", "postgresql://", "postgresql+psycopg://"):
        if database_url.startswith(prefix):
            return "postgresql+psycopg2://" + database_url[len(prefix) :]
    return database_url


def build_engine(database_url: str):
    database_url = normalize_database_url(database_url)
    connect_args: dict = {}
    if database_url.startswith("sqlite"):
        connect_args["check_same_thread"] = False
    elif (
        ("supabase.co" in database_url or "supabase.com" in database_url)
        and "sslmode=" not in database_url
    ):
        connect_args["sslmode"] = "require"
    return create_engine(
        database_url,
        pool_pre_ping=True,
        connect_args=connect_args,
    )


settings = get_settings()
engine = build_engine(settings.database_url)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
