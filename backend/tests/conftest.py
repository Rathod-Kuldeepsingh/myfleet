import shutil
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path
import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from app.core.config import Settings, get_settings
from app.database.connection import Base, get_db
from app.main import create_app

TEST_JWT_SECRET = "quickbill-test-super-secret-key-32-chars-minimum"


def make_jwt(user_id: str, email: str, expired: bool = False) -> str:
    now = datetime.now(timezone.utc)
    exp = now - timedelta(minutes=10) if expired else now + timedelta(hours=1)
    return jwt.encode(
        {
            "sub": user_id,
            "email": email,
            "role": "authenticated",
            "exp": int(exp.timestamp()),
        },
        TEST_JWT_SECRET,
        algorithm="HS256",
    )


@pytest.fixture()
def test_env():
    tmp_dir = Path(tempfile.mkdtemp(prefix="quickbill_test_"))
    db_path = tmp_dir / "test.db"
    storage_dir = tmp_dir / "cloud_storage"
    storage_dir.mkdir(parents=True, exist_ok=True)

    engine = create_engine(
        f"sqlite:///{db_path}",
        connect_args={"check_same_thread": False},
    )
    TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    Base.metadata.create_all(bind=engine)

    test_settings = Settings(
        database_url=f"sqlite:///{db_path}",
        supabase_jwt_secret=TEST_JWT_SECRET,
        local_storage_fallback_dir=str(storage_dir),
        max_pdf_upload_bytes=1024 * 1024,
        default_cloud_quota_bytes=10 * 1024 * 1024,
    )

    app = create_app()

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_settings] = lambda: test_settings

    with TestClient(app) as client:
        yield client, storage_dir

    engine.dispose()
    shutil.rmtree(tmp_dir, ignore_errors=True)
