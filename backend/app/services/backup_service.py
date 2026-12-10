import uuid
from datetime import datetime, timezone
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..models.backup import BackupMetadata
from ..models.expense import Expense
from ..models.invoice import Invoice
from ..models.vehicle import Vehicle


def run_backup_snapshot(db: Session, user_id: str) -> BackupMetadata:
    vehicles = list(
        db.scalars(
            select(Vehicle).where(Vehicle.user_id == user_id, Vehicle.is_deleted.is_(False))
        ).all()
    )
    invoices = list(
        db.scalars(
            select(Invoice).where(Invoice.user_id == user_id, Invoice.is_deleted.is_(False))
        ).all()
    )
    expenses = list(
        db.scalars(
            select(Expense).where(Expense.user_id == user_id, Expense.is_deleted.is_(False))
        ).all()
    )

    total_bytes = sum(inv.pdf_size_bytes for inv in invoices)
    now = datetime.now(timezone.utc)
    record = BackupMetadata(
        id=str(uuid.uuid4()),
        user_id=user_id,
        backup_type="cloud_snapshot",
        status="Completed",
        items_count=len(vehicles) + len(invoices) + len(expenses),
        total_bytes=total_bytes,
        notes=f"{len(vehicles)} vehicles, {len(invoices)} invoices, {len(expenses)} expenses",
        created_at=now,
        completed_at=now,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    return record


def get_backup_status(db: Session, user_id: str) -> dict:
    latest = db.scalar(
        select(BackupMetadata)
        .where(BackupMetadata.user_id == user_id)
        .order_by(BackupMetadata.created_at.desc())
        .limit(1)
    )
    return {
        "status": latest.status if latest else "No Backup Yet",
        "last_backup_at": latest.completed_at.isoformat() if latest and latest.completed_at else None,
        "items_count": latest.items_count if latest else 0,
        "total_bytes": latest.total_bytes if latest else 0,
    }


def list_backup_history(db: Session, user_id: str, limit: int = 50) -> list[BackupMetadata]:
    stmt = (
        select(BackupMetadata)
        .where(BackupMetadata.user_id == user_id)
        .order_by(BackupMetadata.created_at.desc())
        .limit(limit)
    )
    return list(db.scalars(stmt).all())
