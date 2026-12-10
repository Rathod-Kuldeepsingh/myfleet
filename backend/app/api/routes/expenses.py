from uuid import UUID
from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...schemas.expense import ExpenseBase, ExpenseResponse, ExpenseUpsert
from ...services import expense_service

router = APIRouter(prefix="/api/expenses", tags=["Expenses"])


@router.post("", response_model=ExpenseResponse, status_code=status.HTTP_201_CREATED)
def create_or_upsert_expense(
    payload: ExpenseUpsert,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return expense_service.upsert_expense(db, current_user.user_id, payload)


@router.get("", response_model=list[ExpenseResponse])
def get_expenses(
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    vehicle_id: str | None = Query(default=None),
    category: str | None = Query(default=None),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return expense_service.list_expenses(
        db,
        current_user.user_id,
        limit=limit,
        offset=offset,
        vehicle_id=vehicle_id,
        category=category,
    )


@router.put("/{expense_id}", response_model=ExpenseResponse)
def update_expense(
    expense_id: str,
    payload: ExpenseBase,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    upsert_data = ExpenseUpsert(id=UUID(expense_id), **payload.model_dump())
    return expense_service.upsert_expense(db, current_user.user_id, upsert_data)


@router.delete("/{expense_id}", response_model=ExpenseResponse)
def delete_expense(
    expense_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return expense_service.delete_expense(db, current_user.user_id, expense_id)
