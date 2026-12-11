from sqlalchemy import String, TypeDecorator, create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker
from ..core.config import get_settings


class Base(DeclarativeBase):
    pass


class StrUUID(TypeDecorator):
    """Coerces PostgreSQL UUID values to str on read/bind while keeping VARCHAR(36) on SQLite."""

    impl = String(36)
    cache_ok = True

    def process_bind_param(self, value, dialect):
        if value is None:
            return None
        return str(value)

    def process_result_value(self, value, dialect):
        if value is None:
            return None
        return str(value)


def normalize_database_url(database_url: str) -> str:
    """Normalize Supabase/Render Postgres URLs to psycopg2 and encode unescaped '@' in passwords."""
    for prefix in ("postgres://", "postgresql://", "postgresql+psycopg://"):
        if database_url.startswith(prefix):
            database_url = "postgresql+psycopg2://" + database_url[len(prefix) :]
            break

    if database_url.startswith("postgresql+psycopg2://") and "@" in database_url:
        scheme, rest = database_url.split("://", 1)
        if "@" in rest:
            auth, host_part = rest.rsplit("@", 1)
            if ":" in auth:
                user, password = auth.split(":", 1)
                if "@" in password:
                    password = password.replace("@", "%40")
                    database_url = f"{scheme}://{user}:{password}@{host_part}"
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
