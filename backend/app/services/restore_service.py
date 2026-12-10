import uuid
from datetime import datetime, timezone
from sqlalchemy.orm import Session
from ..models.backup import BackupMetadata
from .sync_service import pull_sync


def prepare_restore_manifest(
    db: Session,
    user_id: str,
    month_key: str | None = None,
    vehicle_id: str | None = None,
) -> dict:
    pulled = pull_sync(db, user_id, month_key=month_key, vehicle_id=vehicle_id)
    vehicles = pulled["vehicles"]
    invoices = pulled["invoices"]
    expenses = pulled["expenses"]
    archives = pulled["archives"]

    now = datetime.now(timezone.utc)
    log = BackupMetadata(
        id=str(uuid.uuid4()),
        user_id=user_id,
        backup_type="restore",
        status="Ready",
        items_count=len(vehicles) + len(invoices) + len(expenses),
        total_bytes=sum(inv.pdf_size_bytes for inv in invoices) + sum(a.size_bytes for a in archives),
        notes=f"Restore filter month={month_key or 'all'}, vehicle={vehicle_id or 'all'}",
        created_at=now,
        completed_at=now,
    )
    db.add(log)
    db.commit()

    return {
        "restore_id": log.id,
        "status": "Ready",
        "counts": {
            "vehicles": len(vehicles),
            "invoices": len(invoices),
            "expenses": len(expenses),
            "archives": len(archives),
            "individual_pdfs": sum(1 for inv in invoices if inv.cloud_pdf_path),
        },
    }


def get_restore_status(db: Session, user_id: str) -> dict:
    from sqlalchemy import select
    latest = db.scalar(
        select(BackupMetadata)
        .where(BackupMetadata.user_id == user_id, BackupMetadata.backup_type == "restore")
        .order_by(BackupMetadata.created_at.desc())
        .limit(1)
    )
    return {
        "status": latest.status if latest else "Idle",
        "last_restore_at": latest.created_at.isoformat() if latest else None,
        "items_count": latest.items_count if latest else 0,
        "notes": latest.notes if latest else None,
    }
