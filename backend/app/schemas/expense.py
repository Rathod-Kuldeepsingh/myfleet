from datetime import datetime
from typing import Optional
from uuid import UUID
from pydantic import BaseModel, ConfigDict, Field
from .common import StrId


class ExpenseBase(BaseModel):
    vehicle_id: Optional[UUID] = None
    vehicle_number: Optional[str] = Field(default=None, max_length=64)
    category: str = Field(..., min_length=1, max_length=64)
    amount: float = Field(..., gt=0)
    expense_date: datetime
    description: str = Field(default="")
    notes: Optional[str] = None
    is_deleted: bool = False


class ExpenseUpsert(ExpenseBase):
    id: UUID
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None


class ExpenseResponse(ExpenseBase):
    model_config = ConfigDict(from_attributes=True)

    id: StrId
    user_id: StrId
    vehicle_id: Optional[StrId] = None
    created_at: datetime
    updated_at: datetime
