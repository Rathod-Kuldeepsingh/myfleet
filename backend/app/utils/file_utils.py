import hashlib
import os
import re
from pathlib import Path
from fastapi import HTTPException, status

SAFE_ID_PATTERN = re.compile(r"^[a-zA-Z0-9_-]{1,128}$")


def sanitize_identifier(value: str, label: str = "identifier") -> str:
    cleaned = value.strip()
    if not SAFE_ID_PATTERN.match(cleaned):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid {label}.",
        )
    return cleaned


def resolve_safe_path(base_dir: Path, *parts: str) -> Path:
    base_resolved = base_dir.resolve()
    candidate = base_resolved.joinpath(*parts).resolve()
    if os.path.commonpath([str(base_resolved), str(candidate)]) != str(base_resolved):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Path traversal attempt blocked.",
        )
    return candidate


def validate_pdf_bytes(data: bytes, filename: str | None, max_bytes: int) -> None:
    if len(data) == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded PDF file is empty.",
        )
    if len(data) > max_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"File exceeds maximum allowed size ({max_bytes} bytes).",
        )
    if filename and not filename.lower().endswith(".pdf"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only .pdf files are permitted.",
        )
    if not data.startswith(b"%PDF"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid PDF signature.",
        )


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()
