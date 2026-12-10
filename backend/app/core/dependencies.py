from functools import lru_cache
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from slowapi import Limiter
from slowapi.util import get_remote_address
from sqlalchemy.orm import Session
from ..database.connection import get_db
from .config import Settings, get_settings
from .security import AuthenticatedUser, SupabaseJWTVerifier

bearer_scheme = HTTPBearer(auto_error=False)
limiter = Limiter(key_func=get_remote_address)


@lru_cache(maxsize=4)
def _cached_verifier(
    supabase_url: str,
    jwt_secret: str,
    anon_key: str,
    service_role_key: str,
) -> SupabaseJWTVerifier:
    return SupabaseJWTVerifier(
        Settings(
            supabase_url=supabase_url,
            supabase_jwt_secret=jwt_secret,
            supabase_anon_key=anon_key,
            supabase_service_role_key=service_role_key,
        )
    )


def get_jwt_verifier(settings: Settings = Depends(get_settings)) -> SupabaseJWTVerifier:
    return _cached_verifier(
        settings.supabase_url,
        settings.supabase_jwt_secret,
        settings.supabase_anon_key,
        settings.supabase_service_role_key,
    )


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    verifier: SupabaseJWTVerifier = Depends(get_jwt_verifier),
) -> AuthenticatedUser:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header with Bearer token required.",
        )
    return verifier.verify_token(credentials.credentials)


def get_db_session(db: Session = Depends(get_db)) -> Session:
    return db


def client_rate_key(request: Request) -> str:
    return get_remote_address(request)
