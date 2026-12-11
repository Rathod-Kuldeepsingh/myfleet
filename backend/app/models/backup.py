from datetime import datetime, timezone
from sqlalchemy import BigInteger, Boolean, DateTime, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column
from ..database.connection import Base, StrUUID


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class BackupMetadata(Base):
    __tablename__ = "backup_metadata"

    id: Mapped[str] = mapped_column(StrUUID(), primary_key=True)
    user_id: Mapped[str] = mapped_column(StrUUID(), nullable=False, index=True)
    backup_type: Mapped[str] = mapped_column(String(64), nullable=False, default="sync")
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="Completed")
    items_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    total_bytes: Mapped[int] = mapped_column(BigInteger, nullable=False, default=0)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class ArchiveMetadata(Base):
    __tablename__ = "archive_metadata"

    id: Mapped[str] = mapped_column(StrUUID(), primary_key=True)
    user_id: Mapped[str] = mapped_column(StrUUID(), nullable=False, index=True)
    archive_name: Mapped[str] = mapped_column(String(255), nullable=False)
    month_key: Mapped[str] = mapped_column(String(16), nullable=False, index=True)
    pdf_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    size_bytes: Mapped[int] = mapped_column(BigInteger, nullable=False, default=0)
    cloud_path: Mapped[str] = mapped_column(String(512), nullable=False)
    manifest_json: Mapped[str] = mapped_column(Text, nullable=False, default="{}")
    sha256_checksum: Mapped[str] = mapped_column(String(128), nullable=False, default="")
    verified: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    originals_cleaned: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class SyncHistory(Base):
    __tablename__ = "sync_history"

    id: Mapped[str] = mapped_column(StrUUID(), primary_key=True)
    user_id: Mapped[str] = mapped_column(StrUUID(), nullable=False, index=True)
    direction: Mapped[str] = mapped_column(String(32), nullable=False)  # push | pull
    vehicles_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    invoices_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    expenses_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="Completed")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
