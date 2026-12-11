from datetime import datetime, timezone
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..core.config import Settings
from ..core.security import same_owner
from ..models.invoice import Invoice
from ..models.vehicle import Vehicle
from ..schemas.invoice import InvoiceResponse, InvoiceUpsert
from ..utils.file_utils import sanitize_identifier
from .storage_service import StorageService


def list_invoices(
    db: Session,
    user_id: str,
    limit: int = 100,
    offset: int = 0,
    payment_status: str | None = None,
    vehicle_id: str | None = None,
) -> list[Invoice]:
    stmt = select(Invoice).where(Invoice.user_id == user_id, Invoice.is_deleted.is_(False))
    if payment_status:
        stmt = stmt.where(Invoice.payment_status == payment_status)
    if vehicle_id:
        stmt = stmt.where(Invoice.vehicle_id == vehicle_id)
    stmt = stmt.order_by(Invoice.invoice_date.desc()).limit(limit).offset(offset)
    return list(db.scalars(stmt).all())


def get_invoice(db: Session, user_id: str, invoice_id: str) -> Invoice:
    inv = db.get(Invoice, invoice_id)
    if inv is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Invoice not found.")
    if not same_owner(inv.user_id, user_id):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied: invoice belongs to another user.",
        )
    return inv


def _resolve_valid_vehicle_id(db: Session, user_id: str, vehicle_id) -> str | None:
    if not vehicle_id:
        return None
    vid = str(vehicle_id)
    veh = db.get(Vehicle, vid)
    if veh is None or not same_owner(veh.user_id, user_id):
        return None
    return vid


def upsert_invoice(db: Session, user_id: str, data: InvoiceUpsert) -> Invoice:
    iid = str(data.id)
    existing = db.get(Invoice, iid)
    now = datetime.now(timezone.utc)
    safe_vehicle_id = _resolve_valid_vehicle_id(db, user_id, data.vehicle_id)

    if existing is not None:
        if not same_owner(existing.user_id, user_id):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied: invoice belongs to another user.",
            )
        existing.invoice_number = data.invoice_number
        existing.invoice_date = data.invoice_date
        existing.customer_name = data.customer_name
        existing.customer_address = data.customer_address
        existing.booked_by = data.booked_by
        existing.guest_name = data.guest_name
        existing.vehicle_id = safe_vehicle_id
        existing.vehicle_number = data.vehicle_number
        existing.vehicle_type = data.vehicle_type
        existing.duty_type = data.duty_type
        existing.trip_description = data.trip_description
        existing.start_datetime = data.start_datetime
        existing.end_datetime = data.end_datetime
        existing.starting_km = data.starting_km
        existing.closing_km = data.closing_km
        existing.total_km = data.total_km
        existing.per_km_rate = data.per_km_rate
        existing.per_hour_rate = data.per_hour_rate
        existing.local_base_fare = data.local_base_fare
        existing.daily_allowance = data.daily_allowance
        existing.office_withdrawal = data.office_withdrawal
        existing.extra_km = data.extra_km
        existing.extra_hours = data.extra_hours
        existing.extra_hour_rate = data.extra_hour_rate
        existing.toll_and_tax = data.toll_and_tax
        existing.additional_charges = data.additional_charges
        existing.total_amount = data.total_amount
        existing.payment_status = data.payment_status
        existing.payment_method = data.payment_method
        if data.pdf_size_bytes > 0:
            existing.pdf_size_bytes = data.pdf_size_bytes
        if data.cloud_pdf_path:
            existing.cloud_pdf_path = data.cloud_pdf_path
        existing.is_deleted = data.is_deleted
        existing.updated_at = data.updated_at or now
        db.commit()
        db.refresh(existing)
        return existing

    # Prevent duplicate invoice numbers for the same user (idempotent retry check)
    dup = db.scalar(
        select(Invoice).where(
            Invoice.user_id == user_id,
            Invoice.invoice_number == data.invoice_number,
            Invoice.is_deleted.is_(False),
        )
    )
    if dup is not None and dup.id != iid:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Invoice number {data.invoice_number} already exists.",
        )

    inv = Invoice(
        id=iid,
        user_id=user_id,
        invoice_number=data.invoice_number,
        invoice_date=data.invoice_date,
        customer_name=data.customer_name,
        customer_address=data.customer_address,
        booked_by=data.booked_by,
        guest_name=data.guest_name,
        vehicle_id=safe_vehicle_id,
        vehicle_number=data.vehicle_number,
        vehicle_type=data.vehicle_type,
        duty_type=data.duty_type,
        trip_description=data.trip_description,
        start_datetime=data.start_datetime,
        end_datetime=data.end_datetime,
        starting_km=data.starting_km,
        closing_km=data.closing_km,
        total_km=data.total_km,
        per_km_rate=data.per_km_rate,
        per_hour_rate=data.per_hour_rate,
        local_base_fare=data.local_base_fare,
        daily_allowance=data.daily_allowance,
        office_withdrawal=data.office_withdrawal,
        extra_km=data.extra_km,
        extra_hours=data.extra_hours,
        extra_hour_rate=data.extra_hour_rate,
        toll_and_tax=data.toll_and_tax,
        additional_charges=data.additional_charges,
        total_amount=data.total_amount,
        payment_status=data.payment_status,
        payment_method=data.payment_method,
        pdf_size_bytes=data.pdf_size_bytes,
        cloud_pdf_path=data.cloud_pdf_path,
        is_deleted=data.is_deleted,
        created_at=data.created_at or now,
        updated_at=data.updated_at or now,
    )
    db.add(inv)
    db.commit()
    db.refresh(inv)
    return inv


def delete_invoice(
    db: Session,
    user_id: str,
    invoice_id: str,
    storage: StorageService | None = None,
    settings: Settings | None = None,
) -> InvoiceResponse:
    inv = get_invoice(db, user_id, invoice_id)
    snapshot = InvoiceResponse.model_validate(inv).model_copy(update={"is_deleted": True})

    if storage is not None and settings is not None:
        safe_invoice_id = sanitize_identifier(invoice_id, "invoice_id")
        candidate_paths = {
            path
            for path in (inv.cloud_pdf_path, f"{user_id}/invoices/{safe_invoice_id}.pdf")
            if path
        }
        for obj_path in candidate_paths:
            try:
                storage.delete_object(settings.supabase_storage_bucket_pdfs, obj_path)
            except Exception:
                # Proceed with DB deletion even if object was never uploaded or already removed.
                pass

    db.delete(inv)
    db.commit()
    return snapshot
