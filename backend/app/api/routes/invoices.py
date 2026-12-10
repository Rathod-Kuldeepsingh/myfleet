from uuid import UUID
from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session
from ...core.config import Settings, get_settings
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...schemas.invoice import InvoiceBase, InvoiceResponse, InvoiceUpsert
from ...services import invoice_service
from ...services.storage_service import StorageService
from .storage import get_storage_service

router = APIRouter(prefix="/api/invoices", tags=["Invoices"])


@router.post("", response_model=InvoiceResponse, status_code=status.HTTP_201_CREATED)
def create_or_upsert_invoice(
    payload: InvoiceUpsert,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return invoice_service.upsert_invoice(db, current_user.user_id, payload)


@router.get("", response_model=list[InvoiceResponse])
def get_invoices(
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    payment_status: str | None = Query(default=None),
    vehicle_id: str | None = Query(default=None),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return invoice_service.list_invoices(
        db,
        current_user.user_id,
        limit=limit,
        offset=offset,
        payment_status=payment_status,
        vehicle_id=vehicle_id,
    )


@router.get("/{invoice_id}", response_model=InvoiceResponse)
def get_invoice_by_id(
    invoice_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return invoice_service.get_invoice(db, current_user.user_id, invoice_id)


@router.put("/{invoice_id}", response_model=InvoiceResponse)
def update_invoice(
    invoice_id: str,
    payload: InvoiceBase,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    upsert_data = InvoiceUpsert(id=UUID(invoice_id), **payload.model_dump())
    return invoice_service.upsert_invoice(db, current_user.user_id, upsert_data)


@router.delete("/{invoice_id}", response_model=InvoiceResponse)
def delete_invoice(
    invoice_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
    storage: StorageService = Depends(get_storage_service),
):
    return invoice_service.delete_invoice(
        db,
        current_user.user_id,
        invoice_id,
        storage=storage,
        settings=settings,
    )
