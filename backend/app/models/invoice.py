from datetime import datetime, timezone
from sqlalchemy import BigInteger, Boolean, DateTime, Float, ForeignKey, Index, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column
from ..database.connection import Base, StrUUID


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Invoice(Base):
    __tablename__ = "invoices"

    id: Mapped[str] = mapped_column(StrUUID(), primary_key=True)
    user_id: Mapped[str] = mapped_column(StrUUID(), nullable=False, index=True)
    invoice_number: Mapped[str] = mapped_column(String(64), nullable=False)
    invoice_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    customer_name: Mapped[str] = mapped_column(String(255), nullable=False)
    customer_address: Mapped[str] = mapped_column(Text, nullable=False, default="")
    booked_by: Mapped[str | None] = mapped_column(String(255), nullable=True)
    guest_name: Mapped[str | None] = mapped_column(String(255), nullable=True)
    vehicle_id: Mapped[str | None] = mapped_column(
        StrUUID(), ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True
    )
    vehicle_number: Mapped[str] = mapped_column(String(64), nullable=False)
    vehicle_type: Mapped[str] = mapped_column(String(64), nullable=False, default="Sedan")
    duty_type: Mapped[str] = mapped_column(String(32), nullable=False, default="Local")
    trip_description: Mapped[str] = mapped_column(Text, nullable=False, default="")
    start_datetime: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    end_datetime: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    starting_km: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    closing_km: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    total_km: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    per_km_rate: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    per_hour_rate: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    local_base_fare: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    daily_allowance: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    office_withdrawal: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    extra_km: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    extra_hours: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    extra_hour_rate: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    toll_and_tax: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    additional_charges: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    total_amount: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    payment_status: Mapped[str] = mapped_column(String(32), nullable=False, default="Pending")
    payment_method: Mapped[str] = mapped_column(String(64), nullable=False, default="Cash")
    pdf_size_bytes: Mapped[int] = mapped_column(BigInteger, nullable=False, default=0)
    cloud_pdf_path: Mapped[str | None] = mapped_column(String(512), nullable=True)
    archived_in_id: Mapped[str | None] = mapped_column(StrUUID(), nullable=True)
    is_deleted: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)

    __table_args__ = (
        UniqueConstraint("user_id", "invoice_number", name="uq_invoices_user_number"),
        Index("ix_invoices_user_date", "user_id", "invoice_date", "is_deleted"),
        Index("ix_invoices_vehicle", "user_id", "vehicle_id"),
    )


class Payment(Base):
    __tablename__ = "payments"

    id: Mapped[str] = mapped_column(StrUUID(), primary_key=True)
    user_id: Mapped[str] = mapped_column(StrUUID(), nullable=False, index=True)
    invoice_id: Mapped[str] = mapped_column(
        StrUUID(), ForeignKey("invoices.id", ondelete="CASCADE"), nullable=False
    )
    amount: Mapped[float] = mapped_column(Float, nullable=False)
    payment_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    payment_method: Mapped[str] = mapped_column(String(64), nullable=False, default="Cash")
    reference_number: Mapped[str | None] = mapped_column(String(128), nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)
