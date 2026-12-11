from datetime import datetime
from typing import Optional
from uuid import UUID
from pydantic import BaseModel, ConfigDict, Field
from .common import StrId


class InvoiceBase(BaseModel):
    invoice_number: str = Field(..., min_length=1, max_length=64)
    invoice_date: datetime
    customer_name: str = Field(..., min_length=1, max_length=255)
    customer_address: str = Field(default="")
    booked_by: Optional[str] = Field(default=None, max_length=255)
    guest_name: Optional[str] = Field(default=None, max_length=255)
    vehicle_id: Optional[UUID] = None
    vehicle_number: str = Field(..., min_length=1, max_length=64)
    vehicle_type: str = Field(default="Sedan", max_length=64)
    duty_type: str = Field(default="Local", max_length=32)
    trip_description: str = Field(default="")
    start_datetime: datetime
    end_datetime: datetime
    starting_km: float = Field(default=0.0, ge=0)
    closing_km: float = Field(default=0.0, ge=0)
    total_km: float = Field(default=0.0, ge=0)
    per_km_rate: float = Field(default=0.0, ge=0)
    per_hour_rate: float = Field(default=0.0, ge=0)
    local_base_fare: float = Field(default=0.0, ge=0)
    daily_allowance: float = Field(default=0.0, ge=0)
    office_withdrawal: float = Field(default=0.0, ge=0)
    extra_km: float = Field(default=0.0, ge=0)
    extra_hours: float = Field(default=0.0, ge=0)
    extra_hour_rate: float = Field(default=0.0, ge=0)
    toll_and_tax: float = Field(default=0.0, ge=0)
    additional_charges: float = Field(default=0.0, ge=0)
    total_amount: float = Field(..., ge=0)
    payment_status: str = Field(default="Pending", max_length=32)
    payment_method: str = Field(default="Cash", max_length=64)
    pdf_size_bytes: int = Field(default=0, ge=0)
    cloud_pdf_path: Optional[str] = None
    is_deleted: bool = False


class InvoiceUpsert(InvoiceBase):
    id: UUID
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None


class InvoiceResponse(InvoiceBase):
    model_config = ConfigDict(from_attributes=True)

    id: StrId
    user_id: StrId
    vehicle_id: Optional[StrId] = None
    archived_in_id: Optional[StrId] = None
    created_at: datetime
    updated_at: datetime
