from datetime import datetime, timezone
from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Index, String, Text
from sqlalchemy.orm import Mapped, mapped_column
from ..database.connection import Base, StrUUID


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Expense(Base):
    __tablename__ = "expenses"

    id: Mapped[str] = mapped_column(StrUUID(), primary_key=True)
    user_id: Mapped[str] = mapped_column(StrUUID(), nullable=False, index=True)
    vehicle_id: Mapped[str | None] = mapped_column(
        StrUUID(), ForeignKey("vehicles.id", ondelete="SET NULL"), nullable=True
    )
    vehicle_number: Mapped[str | None] = mapped_column(String(64), nullable=True)
    category: Mapped[str] = mapped_column(String(64), nullable=False)
    amount: Mapped[float] = mapped_column(Float, nullable=False)
    expense_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    description: Mapped[str] = mapped_column(Text, nullable=False, default="")
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    is_deleted: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)

    __table_args__ = (
        Index("ix_expenses_user_date", "user_id", "expense_date", "is_deleted"),
        Index("ix_expenses_vehicle", "user_id", "vehicle_id"),
    )
