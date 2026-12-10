import uuid
from datetime import datetime, timezone
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..models.backup import ArchiveMetadata, SyncHistory
from ..models.expense import Expense
from ..models.invoice import Invoice
from ..models.vehicle import Vehicle
from ..schemas.backup import SyncPushRequest, SyncPushResponse
from . import expense_service, invoice_service, vehicle_service


def push_sync(db: Session, user_id: str, payload: SyncPushRequest) -> SyncPushResponse:
    v_count = 0
    i_count = 0
    e_count = 0

    for veh in payload.vehicles:
        vehicle_service.upsert_vehicle(db, user_id, veh)
        v_count += 1

    for inv in payload.invoices:
        invoice_service.upsert_invoice(db, user_id, inv)
        i_count += 1

    for exp in payload.expenses:
        expense_service.upsert_expense(db, user_id, exp)
        e_count += 1

    history = SyncHistory(
        id=str(uuid.uuid4()),
        user_id=user_id,
        direction="push",
        vehicles_count=v_count,
        invoices_count=i_count,
        expenses_count=e_count,
        status="Completed",
        created_at=datetime.now(timezone.utc),
    )
    db.add(history)
    db.commit()

    return SyncPushResponse(
        vehicles_synced=v_count,
        invoices_synced=i_count,
        expenses_synced=e_count,
    )


def pull_sync(
    db: Session,
    user_id: str,
    since: datetime | None = None,
    month_key: str | None = None,
    vehicle_id: str | None = None,
) -> dict:
    v_stmt = select(Vehicle).where(Vehicle.user_id == user_id, Vehicle.is_deleted.is_(False))
    i_stmt = select(Invoice).where(Invoice.user_id == user_id, Invoice.is_deleted.is_(False))
    e_stmt = select(Expense).where(Expense.user_id == user_id, Expense.is_deleted.is_(False))
    a_stmt = select(ArchiveMetadata).where(ArchiveMetadata.user_id == user_id)

    if since is not None:
        v_stmt = v_stmt.where(Vehicle.updated_at >= since)
        i_stmt = i_stmt.where(Invoice.updated_at >= since)
        e_stmt = e_stmt.where(Expense.updated_at >= since)

    if vehicle_id:
        v_stmt = v_stmt.where(Vehicle.id == vehicle_id)
        i_stmt = i_stmt.where(Invoice.vehicle_id == vehicle_id)
        e_stmt = e_stmt.where(Expense.vehicle_id == vehicle_id)

    if month_key:
        a_stmt = a_stmt.where(ArchiveMetadata.month_key == month_key)

    vehicles = list(db.scalars(v_stmt).all())
    invoices = list(db.scalars(i_stmt).all())
    expenses = list(db.scalars(e_stmt).all())
    archives = list(db.scalars(a_stmt).all())

    if month_key:
        invoices = [
            inv for inv in invoices if inv.invoice_date.strftime("%Y-%m") == month_key
        ]
        expenses = [
            exp for exp in expenses if exp.expense_date.strftime("%Y-%m") == month_key
        ]

    db.add(
        SyncHistory(
            id=str(uuid.uuid4()),
            user_id=user_id,
            direction="pull",
            vehicles_count=len(vehicles),
            invoices_count=len(invoices),
            expenses_count=len(expenses),
            status="Completed",
            created_at=datetime.now(timezone.utc),
        )
    )
    db.commit()

    return {
        "vehicles": vehicles,
        "invoices": invoices,
        "expenses": expenses,
        "archives": archives,
    }


def get_sync_status(db: Session, user_id: str) -> dict:
    latest = db.scalar(
        select(SyncHistory)
        .where(SyncHistory.user_id == user_id)
        .order_by(SyncHistory.created_at.desc())
        .limit(1)
    )
    return {
        "status": latest.status if latest else "Never Synced",
        "last_sync_at": latest.created_at.isoformat() if latest else None,
        "last_direction": latest.direction if latest else None,
    }
