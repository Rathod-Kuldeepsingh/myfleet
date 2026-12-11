from datetime import datetime
from typing import Optional
from pydantic import BaseModel, ConfigDict, Field
from .common import StrId
from .expense import ExpenseResponse, ExpenseUpsert
from .invoice import InvoiceResponse, InvoiceUpsert
from .vehicle import VehicleResponse, VehicleUpsert


class SyncPushRequest(BaseModel):
    vehicles: list[VehicleUpsert] = Field(default_factory=list)
    invoices: list[InvoiceUpsert] = Field(default_factory=list)
    expenses: list[ExpenseUpsert] = Field(default_factory=list)


class SyncPushResponse(BaseModel):
    vehicles_synced: int
    invoices_synced: int
    expenses_synced: int
    status: str = "Completed"


class ArchiveMetadataResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: StrId
    archive_name: str
    month_key: str
    pdf_count: int
    size_bytes: int
    cloud_path: str
    sha256_checksum: str
    verified: bool
    originals_cleaned: bool
    created_at: datetime


class SyncPullResponse(BaseModel):
    vehicles: list[VehicleResponse]
    invoices: list[InvoiceResponse]
    expenses: list[ExpenseResponse]
    archives: list[ArchiveMetadataResponse]


class BackupMetadataResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: StrId
    backup_type: str
    status: str
    items_count: int
    total_bytes: int
    notes: Optional[str] = None
    created_at: datetime
    completed_at: Optional[datetime] = None


class ArchiveCreateRequest(BaseModel):
    older_than_days: int = Field(default=30, ge=0, le=3650)
    delete_originals_after_verify: bool = False


class StorageCleanupRequest(BaseModel):
    archive_id: str = Field(..., min_length=1)
    confirmed: bool = False


class RestoreStartRequest(BaseModel):
    month_key: Optional[str] = Field(default=None, pattern=r"^\d{4}-\d{2}$")
    vehicle_id: Optional[str] = None


class StorageUsageResponse(BaseModel):
    cloud_storage_used_bytes: int
    cloud_quota_bytes: int
    available_bytes: int
    usage_percentage: float
    warning_level: str
    pdf_count: int
    zip_archive_count: int
    local_storage_used_bytes: int = 0
    cloud_backup_status: str
    archives: list[ArchiveMetadataResponse]
