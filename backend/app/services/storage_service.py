from pathlib import Path
from typing import Optional
from fastapi import HTTPException, status
from supabase import Client, create_client
from ..core.config import Settings
from ..utils.file_utils import resolve_safe_path, sanitize_identifier


class StorageService:
    """Manages private PDF & ZIP archive object storage via Supabase Storage or local fallback."""

    def __init__(self, settings: Settings):
        self.settings = settings
        self._supabase: Optional[Client] = None
        url = (settings.supabase_url or "").strip()
        service_key = (settings.supabase_service_role_key or "").strip()
        if url and service_key:
            self._supabase = create_client(url, service_key)

    @property
    def uses_supabase(self) -> bool:
        return self._supabase is not None

    def _bucket_root(self, bucket: str) -> Path:
        if not (self.settings.database_url or "").strip().startswith("sqlite"):
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail=(
                    "Supabase Storage is not configured on backend: "
                    "set SUPABASE_SERVICE_ROLE_KEY in environment variables."
                ),
            )
        root = Path(self.settings.local_storage_fallback_dir) / sanitize_identifier(bucket, "bucket")
        root.mkdir(parents=True, exist_ok=True)
        return root

    def upload_bytes(self, bucket: str, object_path: str, data: bytes, content_type: str) -> str:
        clean_parts = [sanitize_identifier(p.replace(".", "_"), "path") if "/" not in p else p for p in []]
        _ = clean_parts  # keep linter happy
        if self._supabase is not None:
            try:
                self._supabase.storage.from_(bucket).upload(
                    path=object_path,
                    file=data,
                    file_options={"content-type": content_type, "upsert": "true"},
                )
            except Exception as exc:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Cloud storage upload failed ({bucket}): {exc}",
                ) from exc
            return object_path

        parts = object_path.split("/")
        target = resolve_safe_path(self._bucket_root(bucket), *parts)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        return object_path

    def download_bytes(self, bucket: str, object_path: str) -> bytes:
        if self._supabase is not None:
            try:
                return self._supabase.storage.from_(bucket).download(object_path)
            except Exception as exc:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Cloud storage download failed ({bucket}): {exc}",
                ) from exc

        parts = object_path.split("/")
        target = resolve_safe_path(self._bucket_root(bucket), *parts)
        if not target.exists():
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Stored cloud object not found.",
            )
        return target.read_bytes()

    def delete_object(self, bucket: str, object_path: str) -> None:
        if self._supabase is not None:
            self._supabase.storage.from_(bucket).remove([object_path])
            return

        parts = object_path.split("/")
        target = resolve_safe_path(self._bucket_root(bucket), *parts)
        if target.exists():
            target.unlink()

    def object_exists(self, bucket: str, object_path: str) -> bool:
        if self._supabase is not None:
            folder = "/".join(object_path.split("/")[:-1])
            name = object_path.split("/")[-1]
            try:
                items = self._supabase.storage.from_(bucket).list(
                    folder,
                    {"limit": 100, "search": name},
                )
            except Exception as exc:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Cloud storage verification failed ({bucket}): {exc}",
                ) from exc
            return any(item.get("name") == name for item in (items or []))

        parts = object_path.split("/")
        target = resolve_safe_path(self._bucket_root(bucket), *parts)
        return target.exists()
