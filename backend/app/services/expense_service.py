from datetime import datetime, timezone
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..models.expense import Expense
from ..schemas.expense import ExpenseUpsert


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


def upsert_expense(db: Session, user_id: str, data: ExpenseUpsert) -> Expense:
    eid = str(data.id)
    existing = db.get(Expense, eid)
    now = datetime.now(timezone.utc)

    if existing is not None:
        if existing.user_id != user_id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied: expense belongs to another user.",
            )
        existing.vehicle_id = str(data.vehicle_id) if data.vehicle_id else None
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
        vehicle_id=str(data.vehicle_id) if data.vehicle_id else None,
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


def delete_expense(db: Session, user_id: str, expense_id: str) -> Expense:
    exp = db.get(Expense, expense_id)
    if exp is None or exp.user_id != user_id:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Expense not found.")
    exp.is_deleted = True
    exp.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(exp)
    return exp
