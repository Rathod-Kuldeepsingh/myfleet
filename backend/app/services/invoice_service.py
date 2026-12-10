from datetime import datetime, timezone
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..models.invoice import Invoice
from ..schemas.invoice import InvoiceUpsert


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
    if inv.user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied: invoice belongs to another user.",
        )
    return inv


def upsert_invoice(db: Session, user_id: str, data: InvoiceUpsert) -> Invoice:
    iid = str(data.id)
    existing = db.get(Invoice, iid)
    now = datetime.now(timezone.utc)

    if existing is not None:
        if existing.user_id != user_id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied: invoice belongs to another user.",
            )
        existing.invoice_number = data.invoice_number
        existing.invoice_date = data.invoice_date
        existing.customer_name = data.customer_name
        existing.customer_address = data.customer_address
        existing.guest_name = data.guest_name
        existing.vehicle_id = str(data.vehicle_id) if data.vehicle_id else None
        existing.vehicle_number = data.vehicle_number
        existing.vehicle_type = data.vehicle_type
        existing.start_datetime = data.start_datetime
        existing.end_datetime = data.end_datetime
        existing.total_km = data.total_km
        existing.per_km_rate = data.per_km_rate
        existing.per_hour_rate = data.per_hour_rate
        existing.extra_km = data.extra_km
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
        guest_name=data.guest_name,
        vehicle_id=str(data.vehicle_id) if data.vehicle_id else None,
        vehicle_number=data.vehicle_number,
        vehicle_type=data.vehicle_type,
        start_datetime=data.start_datetime,
        end_datetime=data.end_datetime,
        total_km=data.total_km,
        per_km_rate=data.per_km_rate,
        per_hour_rate=data.per_hour_rate,
        extra_km=data.extra_km,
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


def delete_invoice(db: Session, user_id: str, invoice_id: str) -> Invoice:
    inv = get_invoice(db, user_id, invoice_id)
    inv.is_deleted = True
    inv.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(inv)
    return inv
