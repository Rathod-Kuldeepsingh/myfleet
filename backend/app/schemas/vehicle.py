from datetime import datetime
from typing import Optional
from uuid import UUID
from pydantic import BaseModel, ConfigDict, Field
from .common import StrId


class VehicleBase(BaseModel):
    vehicle_number: str = Field(..., min_length=2, max_length=64)
    vehicle_name: str = Field(..., min_length=1, max_length=255)
    vehicle_type: str = Field(..., min_length=1, max_length=64)
    model: str = Field(default="", max_length=128)
    registration_date: Optional[datetime] = None
    insurance_details: Optional[str] = None
    status: str = Field(default="Active", max_length=64)
    is_deleted: bool = False


class VehicleUpsert(VehicleBase):
    id: UUID
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None


class VehicleResponse(VehicleBase):
    model_config = ConfigDict(from_attributes=True)

    id: StrId
    user_id: StrId
    created_at: datetime
    updated_at: datetime
