from datetime import datetime, timezone
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..core.security import same_owner
from ..models.expense import Expense
from ..models.vehicle import Vehicle
from ..schemas.expense import ExpenseResponse, ExpenseUpsert


def list_expenses(
    db: Session,
    user_id: str,
    limit: int = 100,
    offset: int = 0,
    vehicle_id: str | None = None,
    category: str | None = None,
) -> list[Expense]:
    stmt = select(Expense).where(Expense.user_id == user_id, Expense.is_deleted.is_(False))
    if vehicle_id:
        stmt = stmt.where(Expense.vehicle_id == vehicle_id)
    if category:
        stmt = stmt.where(Expense.category == category)
    stmt = stmt.order_by(Expense.expense_date.desc()).limit(limit).offset(offset)
    return list(db.scalars(stmt).all())


def _resolve_valid_vehicle_id(db: Session, user_id: str, vehicle_id) -> str | None:
    if not vehicle_id:
        return None
    vid = str(vehicle_id)
    veh = db.get(Vehicle, vid)
    if veh is None or not same_owner(veh.user_id, user_id):
        return None
    return vid


def upsert_expense(db: Session, user_id: str, data: ExpenseUpsert) -> Expense:
    eid = str(data.id)
    existing = db.get(Expense, eid)
    now = datetime.now(timezone.utc)
    safe_vehicle_id = _resolve_valid_vehicle_id(db, user_id, data.vehicle_id)

    if existing is not None:
        if not same_owner(existing.user_id, user_id):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied: expense belongs to another user.",
            )
        existing.vehicle_id = safe_vehicle_id
        existing.vehicle_number = data.vehicle_number
        existing.category = data.category
        existing.amount = data.amount
        existing.expense_date = data.expense_date
        existing.description = data.description
        existing.notes = data.notes
        existing.is_deleted = data.is_deleted
        existing.updated_at = data.updated_at or now
        db.commit()
        db.refresh(existing)
        return existing

    exp = Expense(
        id=eid,
        user_id=user_id,
        vehicle_id=safe_vehicle_id,
        vehicle_number=data.vehicle_number,
        category=data.category,
        amount=data.amount,
        expense_date=data.expense_date,
        description=data.description,
        notes=data.notes,
        is_deleted=data.is_deleted,
        created_at=data.created_at or now,
        updated_at=data.updated_at or now,
    )
    db.add(exp)
    db.commit()
    db.refresh(exp)
    return exp


def delete_expense(db: Session, user_id: str, expense_id: str) -> ExpenseResponse:
    exp = db.get(Expense, expense_id)
    if exp is None or not same_owner(exp.user_id, user_id):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Expense not found.")
    snapshot = ExpenseResponse.model_validate(exp).model_copy(update={"is_deleted": True})
    db.delete(exp)
    db.commit()
    return snapshot
