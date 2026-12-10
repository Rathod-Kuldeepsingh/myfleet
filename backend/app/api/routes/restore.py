from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...schemas.backup import RestoreStartRequest
from ...services import restore_service

router = APIRouter(prefix="/api/restore", tags=["Restore"])


@router.post("/start")
def start_restore(
    payload: RestoreStartRequest | None = None,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    req = payload or RestoreStartRequest()
    return restore_service.prepare_restore_manifest(
        db,
        current_user.user_id,
        month_key=req.month_key,
        vehicle_id=req.vehicle_id,
    )


@router.get("/status")
def restore_status(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return restore_service.get_restore_status(db, current_user.user_id)
