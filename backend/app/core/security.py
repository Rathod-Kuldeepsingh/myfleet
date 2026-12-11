import logging
import ssl
from dataclasses import dataclass
from typing import Optional
import certifi
import httpx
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


def same_owner(owner_id: object, user_id: str) -> bool:
    """Compare stored UUID/string owner IDs case-insensitively across Postgres UUID and JWT sub."""
    if owner_id is None:
        return False
    return str(owner_id).strip().lower() == str(user_id).strip().lower()


class SupabaseJWTVerifier:
    """Verifies Supabase JWT access tokens and extracts the authenticated user ID (`sub`)."""

    def __init__(self, settings: Settings):
        self.settings = settings
        self._jwks_client: Optional[PyJWKClient] = None
        if settings.supabase_url:
            jwks_url = f"{settings.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json"
            ssl_ctx = ssl.create_default_context(cafile=certifi.where())
            self._jwks_client = PyJWKClient(jwks_url, ssl_context=ssl_ctx)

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
                secret = (self.settings.supabase_jwt_secret or "").strip()
                if secret and not secret.startswith(("http://", "https://")):
                    payload = jwt.decode(
                        token,
                        secret,
                        algorithms=[alg],
                        options={"verify_aud": False},
                    )
                else:
                    api_key = (
                        self.settings.supabase_service_role_key
                        or self.settings.supabase_anon_key
                        or ""
                    ).strip()
                    if self.settings.supabase_url and api_key:
                        return self._verify_via_supabase_auth(token, api_key)
                    logger.error(
                        "Cannot verify %s token: SUPABASE_JWT_SECRET is missing/invalid. "
                        "Set SUPABASE_JWT_SECRET (not the JWKS URL) in backend/.env.",
                        alg,
                    )
                    raise HTTPException(
                        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                        detail="SUPABASE_JWT_SECRET is not configured on backend.",
                    )
            else:
                if not self._jwks_client:
                    logger.error(
                        "Cannot verify %s token: SUPABASE_URL is empty. "
                        "Set SUPABASE_URL in backend/.env.",
                        alg,
                    )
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

    def _verify_via_supabase_auth(self, token: str, api_key: str) -> AuthenticatedUser:
        url = f"{self.settings.supabase_url.rstrip('/')}/auth/v1/user"
        try:
            resp = httpx.get(
                url,
                headers={
                    "Authorization": f"Bearer {token}",
                    "apikey": api_key,
                },
                timeout=8.0,
            )
        except httpx.HTTPError as exc:
            logger.error("Supabase auth verification request failed: %s", exc)
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Failed to verify token with Supabase Auth.",
            ) from exc

        if resp.status_code in (401, 403):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid or expired authentication token.",
            )
        if resp.status_code != 200:
            logger.error("Supabase /auth/v1/user returned %s: %s", resp.status_code, resp.text)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authentication verification failed.",
            )
        data = resp.json()
        user_id = data.get("id")
        if not user_id or not isinstance(user_id, str):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Supabase user payload missing id.",
            )
        return AuthenticatedUser(
            user_id=user_id,
            email=data.get("email"),
            role=data.get("role", "authenticated"),
        )
