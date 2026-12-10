from fastapi import APIRouter, Depends, File, HTTPException, Query, Response, UploadFile, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ...core.config import Settings, get_settings
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...models.backup import ArchiveMetadata
from ...schemas.backup import (
    ArchiveCreateRequest,
    ArchiveMetadataResponse,
    StorageCleanupRequest,
    StorageUsageResponse,
)
from ...services import archive_service, invoice_service
from ...services.storage_service import StorageService
from ...utils.file_utils import sanitize_identifier, validate_pdf_bytes

router = APIRouter(prefix="/api/storage", tags=["Smart Storage & Archives"])


def get_storage_service(settings: Settings = Depends(get_settings)) -> StorageService:
    return StorageService(settings)


@router.get("/usage", response_model=StorageUsageResponse)
def get_storage_usage(
    quota_bytes: int | None = Query(default=None, ge=1048576),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
):
    return archive_service.compute_storage_usage(
        db,
        current_user.user_id,
        settings,
        quota_override=quota_bytes,
    )


@router.get("/archives", response_model=list[ArchiveMetadataResponse])
def list_archives(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    stmt = (
        select(ArchiveMetadata)
        .where(ArchiveMetadata.user_id == current_user.user_id)
        .order_by(ArchiveMetadata.created_at.desc())
    )
    return list(db.scalars(stmt).all())


@router.post("/archive")
def create_archive(
    payload: ArchiveCreateRequest | None = None,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
    storage: StorageService = Depends(get_storage_service),
):
    req = payload or ArchiveCreateRequest()
    return archive_service.archive_older_pdfs(
        db,
        storage,
        settings,
        current_user.user_id,
        older_than_days=req.older_than_days,
        delete_originals_after_verify=req.delete_originals_after_verify,
    )


@router.post("/cleanup")
def cleanup_storage(
    payload: StorageCleanupRequest,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
    storage: StorageService = Depends(get_storage_service),
):
    return archive_service.cleanup_archived_originals(
        db,
        storage,
        settings,
        current_user.user_id,
        archive_id=payload.archive_id,
        confirmed=payload.confirmed,
    )


@router.post("/upload/{invoice_id}")
async def upload_invoice_pdf(
    invoice_id: str,
    file: UploadFile = File(...),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
    storage: StorageService = Depends(get_storage_service),
):
    safe_invoice_id = sanitize_identifier(invoice_id, "invoice_id")
    inv = invoice_service.get_invoice(db, current_user.user_id, safe_invoice_id)

    data = await file.read()
    validate_pdf_bytes(data, file.filename, settings.max_pdf_upload_bytes)

    object_path = f"{current_user.user_id}/invoices/{safe_invoice_id}.pdf"
    storage.upload_bytes(
        settings.supabase_storage_bucket_pdfs,
        object_path,
        data,
        content_type="application/pdf",
    )

    if not storage.object_exists(settings.supabase_storage_bucket_pdfs, object_path):
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="PDF upload verification failed.",
        )

    inv.cloud_pdf_path = object_path
    inv.pdf_size_bytes = len(data)
    db.commit()

    return {
        "invoice_id": safe_invoice_id,
        "cloud_path": object_path,
        "size_bytes": len(data),
        "verified": True,
    }


@router.get("/download/{invoice_id}")
def download_invoice_pdf(
    invoice_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
    storage: StorageService = Depends(get_storage_service),
):
    safe_invoice_id = sanitize_identifier(invoice_id, "invoice_id")
    inv = invoice_service.get_invoice(db, current_user.user_id, safe_invoice_id)
    if not inv.cloud_pdf_path:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No individual cloud PDF available (check monthly ZIP archives).",
        )
    data = storage.download_bytes(settings.supabase_storage_bucket_pdfs, inv.cloud_pdf_path)
    return Response(
        content=data,
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="{inv.invoice_number}.pdf"'},
    )


@router.get("/archives/{archive_id}/download")
def download_archive_zip(
    archive_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
    storage: StorageService = Depends(get_storage_service),
):
    arch = db.get(ArchiveMetadata, archive_id)
    if arch is None or arch.user_id != current_user.user_id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Archive not found.")
    data = storage.download_bytes(settings.supabase_storage_bucket_archives, arch.cloud_path)
    return Response(
        content=data,
        media_type="application/zip",
        headers={"Content-Disposition": f'attachment; filename="{arch.archive_name}"'},
    )
