import json
import uuid
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..core.config import Settings
from ..models.backup import ArchiveMetadata
from ..models.invoice import Invoice
from ..models.user import UserProfile
from ..utils.zip_utils import ArchiveEntrySpec, create_monthly_zip_archive, verify_zip_integrity
from .storage_service import StorageService


def compute_storage_usage(
    db: Session,
    user_id: str,
    settings: Settings,
    quota_override: int | None = None,
) -> dict:
    user = db.get(UserProfile, user_id)
    quota = quota_override or (user.cloud_quota_bytes if user else settings.default_cloud_quota_bytes)

    invoices = list(
        db.scalars(
            select(Invoice).where(Invoice.user_id == user_id, Invoice.is_deleted.is_(False))
        ).all()
    )
    archives = list(
        db.scalars(
            select(ArchiveMetadata)
            .where(ArchiveMetadata.user_id == user_id)
            .order_by(ArchiveMetadata.created_at.desc())
        ).all()
    )

    active_cloud_pdfs = [inv for inv in invoices if inv.cloud_pdf_path]
    pdf_bytes = sum(inv.pdf_size_bytes for inv in active_cloud_pdfs)
    archive_bytes = sum(arch.size_bytes for arch in archives)
    used_bytes = pdf_bytes + archive_bytes
    available_bytes = max(0, quota - used_bytes)
    pct = (used_bytes / quota * 100.0) if quota > 0 else 0.0

    if pct >= 95.0:
        warning_level = "Critical Storage Alert (95%+)"
    elif pct >= 85.0:
        warning_level = "Backup Recommended (85%+)"
    elif pct >= 70.0:
        warning_level = "Storage Warning (70%+)"
    else:
        warning_level = "Healthy"

    return {
        "cloud_storage_used_bytes": used_bytes,
        "cloud_quota_bytes": quota,
        "available_bytes": available_bytes,
        "usage_percentage": round(pct, 2),
        "warning_level": warning_level,
        "pdf_count": len(active_cloud_pdfs),
        "zip_archive_count": len(archives),
        "local_storage_used_bytes": 0,
        "cloud_backup_status": "Synced",
        "archives": archives,
    }


def archive_older_pdfs(
    db: Session,
    storage: StorageService,
    settings: Settings,
    user_id: str,
    older_than_days: int = 30,
    delete_originals_after_verify: bool = False,
) -> dict:
    cutoff = datetime.now(timezone.utc) - timedelta(days=older_than_days)
    invoices = list(
        db.scalars(
            select(Invoice).where(
                Invoice.user_id == user_id,
                Invoice.is_deleted.is_(False),
                Invoice.cloud_pdf_path.is_not(None),
                Invoice.archived_in_id.is_(None),
            )
        ).all()
    )

    eligible = [
        inv for inv in invoices
        if inv.invoice_date.replace(tzinfo=inv.invoice_date.tzinfo or timezone.utc) <= cutoff
    ]
    if not eligible:
        return {
            "archives_created": 0,
            "archived_pdfs": 0,
            "message": "No eligible older cloud PDFs found for archiving.",
            "archives": [],
        }

    by_month: dict[str, list[Invoice]] = defaultdict(list)
    for inv in eligible:
        by_month[inv.invoice_date.strftime("%Y-%m")].append(inv)

    created_archives: list[ArchiveMetadata] = []
    archived_pdf_count = 0

    for month_key, month_invoices in sorted(by_month.items()):
        entries: list[ArchiveEntrySpec] = []
        valid_invoices: list[Invoice] = []
        for inv in month_invoices:
            if not inv.cloud_pdf_path:
                continue
            try:
                pdf_bytes = storage.download_bytes(
                    settings.supabase_storage_bucket_pdfs,
                    inv.cloud_pdf_path,
                )
            except HTTPException:
                continue
            entries.append(
                ArchiveEntrySpec(
                    invoice_id=inv.id,
                    filename=f"{inv.invoice_number}_{inv.id}.pdf",
                    invoice_date=inv.invoice_date.isoformat(),
                    content=pdf_bytes,
                )
            )
            valid_invoices.append(inv)

        if not entries:
            continue

        built = create_monthly_zip_archive(month_key, entries)
        archive_id = str(uuid.uuid4())
        archive_name = f"quickbill_{month_key}_{archive_id[:8]}.zip"
        cloud_path = f"{user_id}/archives/{archive_name}"

        storage.upload_bytes(
            settings.supabase_storage_bucket_archives,
            cloud_path,
            built.zip_bytes,
            content_type="application/zip",
        )

        # Download & re-verify integrity before marking originals eligible for cleanup
        uploaded_bytes = storage.download_bytes(
            settings.supabase_storage_bucket_archives,
            cloud_path,
        )
        verify_zip_integrity(uploaded_bytes)

        meta = ArchiveMetadata(
            id=archive_id,
            user_id=user_id,
            archive_name=archive_name,
            month_key=month_key,
            pdf_count=built.pdf_count,
            size_bytes=built.size_bytes,
            cloud_path=cloud_path,
            manifest_json=built.manifest_json,
            sha256_checksum=built.sha256_checksum,
            verified=True,
            originals_cleaned=False,
            created_at=datetime.now(timezone.utc),
        )
        db.add(meta)

        for inv in valid_invoices:
            inv.archived_in_id = archive_id
            if delete_originals_after_verify and inv.cloud_pdf_path:
                storage.delete_object(
                    settings.supabase_storage_bucket_pdfs,
                    inv.cloud_pdf_path,
                )
                inv.cloud_pdf_path = None
                inv.pdf_size_bytes = 0
                meta.originals_cleaned = True

        archived_pdf_count += built.pdf_count
        created_archives.append(meta)

    db.commit()
    for arch in created_archives:
        db.refresh(arch)

    return {
        "archives_created": len(created_archives),
        "archived_pdfs": archived_pdf_count,
        "message": f"Created {len(created_archives)} verified ZIP archive(s) covering {archived_pdf_count} PDF(s).",
        "archives": created_archives,
    }


def cleanup_archived_originals(
    db: Session,
    storage: StorageService,
    settings: Settings,
    user_id: str,
    archive_id: str,
    confirmed: bool,
) -> dict:
    if not confirmed:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Explicit user confirmation is required before deleting cloud originals.",
        )

    arch = db.get(ArchiveMetadata, archive_id)
    if arch is None or arch.user_id != user_id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Archive not found.")
    if not arch.verified:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot delete originals before archive verification succeeds.",
        )

    # Verify archive exists in cloud storage before deleting originals
    arch_bytes = storage.download_bytes(settings.supabase_storage_bucket_archives, arch.cloud_path)
    verify_zip_integrity(arch_bytes)

    manifest = json.loads(arch.manifest_json)
    invoice_ids = [item["invoice_id"] for item in manifest.get("files", [])]

    deleted_count = 0
    reclaimed_bytes = 0
    for inv_id in invoice_ids:
        inv = db.get(Invoice, inv_id)
        if inv is not None and inv.user_id == user_id and inv.cloud_pdf_path:
            reclaimed_bytes += inv.pdf_size_bytes
            storage.delete_object(settings.supabase_storage_bucket_pdfs, inv.cloud_pdf_path)
            inv.cloud_pdf_path = None
            inv.pdf_size_bytes = 0
            deleted_count += 1

    arch.originals_cleaned = True
    db.commit()

    return {
        "archive_id": archive_id,
        "deleted_cloud_pdfs": deleted_count,
        "reclaimed_bytes": reclaimed_bytes,
        "message": f"Reclaimed {reclaimed_bytes} bytes from {deleted_count} archived cloud PDF(s).",
    }
