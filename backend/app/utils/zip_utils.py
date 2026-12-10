import io
import json
import os
import zipfile
from dataclasses import dataclass
from pathlib import Path
from fastapi import HTTPException, status
from .file_utils import sha256_bytes


@dataclass
class ArchiveEntrySpec:
    invoice_id: str
    filename: str
    invoice_date: str
    content: bytes


@dataclass
class CreatedZipArchive:
    zip_bytes: bytes
    manifest_json: str
    sha256_checksum: str
    size_bytes: int
    pdf_count: int


def create_monthly_zip_archive(
    month_key: str,
    entries: list[ArchiveEntrySpec],
) -> CreatedZipArchive:
    """Builds a ZIP archive containing PDFs and manifest.json, then verifies integrity."""
    buf = io.BytesIO()
    manifest_items: list[dict] = []

    with zipfile.ZipFile(buf, mode="w", compression=zipfile.ZIP_DEFLATED) as zf:
        for entry in entries:
            safe_name = os.path.basename(entry.filename)
            if not safe_name.lower().endswith(".pdf"):
                safe_name = f"{safe_name}.pdf"
            zf.writestr(safe_name, entry.content)
            manifest_items.append(
                {
                    "invoice_id": entry.invoice_id,
                    "file_name": safe_name,
                    "invoice_date": entry.invoice_date,
                    "size_bytes": len(entry.content),
                    "sha256": sha256_bytes(entry.content),
                }
            )

        manifest_payload = {
            "month_key": month_key,
            "pdf_count": len(manifest_items),
            "files": manifest_items,
        }
        manifest_json = json.dumps(manifest_payload, indent=2)
        zf.writestr("manifest.json", manifest_json.encode("utf-8"))

    zip_bytes = buf.getvalue()
    verify_zip_integrity(zip_bytes)

    return CreatedZipArchive(
        zip_bytes=zip_bytes,
        manifest_json=manifest_json,
        sha256_checksum=sha256_bytes(zip_bytes),
        size_bytes=len(zip_bytes),
        pdf_count=len(manifest_items),
    )


def verify_zip_integrity(zip_bytes: bytes) -> None:
    try:
        with zipfile.ZipFile(io.BytesIO(zip_bytes), mode="r") as zf:
            bad_file = zf.testzip()
            if bad_file is not None:
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail=f"ZIP integrity verification failed on {bad_file}.",
                )
            if "manifest.json" not in zf.namelist():
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="ZIP archive missing manifest.json.",
                )
    except zipfile.BadZipFile as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Corrupt ZIP archive.",
        ) from exc


def extract_zip_securely(zip_bytes: bytes, destination_dir: Path) -> list[Path]:
    """Extracts archive entries securely, blocking ZIP Slip / path traversal."""
    destination_dir.mkdir(parents=True, exist_ok=True)
    dest_resolved = destination_dir.resolve()
    extracted_paths: list[Path] = []

    with zipfile.ZipFile(io.BytesIO(zip_bytes), mode="r") as zf:
        for member in zf.infolist():
            if member.is_dir():
                continue
            raw_name = member.filename
            if raw_name.startswith("/") or raw_name.startswith("\\") or ".." in Path(raw_name).parts:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Unsafe ZIP entry blocked: {raw_name}",
                )
            target_path = (dest_resolved / raw_name).resolve()
            if os.path.commonpath([str(dest_resolved), str(target_path)]) != str(dest_resolved):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"ZIP Slip path traversal blocked: {raw_name}",
                )
            target_path.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(member, "r") as src, open(target_path, "wb") as dst:
                dst.write(src.read())
            extracted_paths.append(target_path)

    return extracted_paths
