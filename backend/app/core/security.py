import logging
from dataclasses import dataclass
from typing import Optional
import jwt
from jwt import PyJWKClient
from fastapi import HTTPException, status
from .config import Settings

logger = logging.getLogger("quickbill.security")


@dataclass(frozen=True)
class AuthenticatedUser:
    user_id: str
    email: Optional[str] = None
    role: str = "authenticated"


class SupabaseJWTVerifier:
    """Verifies Supabase JWT access tokens and extracts the authenticated user ID (`sub`)."""

    def __init__(self, settings: Settings):
        self.settings = settings
        self._jwks_client: Optional[PyJWKClient] = None
        if settings.supabase_url:
            jwks_url = f"{settings.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json"
            self._jwks_client = PyJWKClient(jwks_url)

    def verify_token(self, token: str) -> AuthenticatedUser:
        if not token or not token.strip():
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Missing bearer access token.",
            )

        try:
            header = jwt.get_unverified_header(token)
            alg = header.get("alg", "HS256")
        except jwt.PyJWTError as exc:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Malformed authentication token.",
            ) from exc

        payload: dict | None = None
        try:
            if alg.startswith("HS"):
                secret = self.settings.supabase_jwt_secret
                if not secret:
                    raise HTTPException(
                        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                        detail="SUPABASE_JWT_SECRET is not configured on backend.",
                    )
                payload = jwt.decode(
                    token,
                    secret,
                    algorithms=[alg],
                    options={"verify_aud": False},
                )
            else:
                if not self._jwks_client:
                    raise HTTPException(
                        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                        detail="SUPABASE_URL is not configured for asymmetric JWT verification.",
                    )
                signing_key = self._jwks_client.get_signing_key_from_jwt(token)
                payload = jwt.decode(
                    token,
                    signing_key.key,
                    algorithms=[alg],
                    options={"verify_aud": False},
                )
        except HTTPException:
            raise
        except jwt.ExpiredSignatureError as exc:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authentication token has expired.",
            ) from exc
        except jwt.PyJWTError as exc:
            logger.warning("JWT verification failed: %s", exc)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid authentication token.",
            ) from exc

        user_id = payload.get("sub")
        if not user_id or not isinstance(user_id, str):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Token missing subject (user_id).",
            )

        return AuthenticatedUser(
            user_id=user_id,
            email=payload.get("email"),
            role=payload.get("role", "authenticated"),
        )
