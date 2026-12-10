from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...schemas.backup import BackupMetadataResponse
from ...services import backup_service

router = APIRouter(prefix="/api/backup", tags=["Backup"])


@router.post("/sync", response_model=BackupMetadataResponse)
def sync_backup(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return backup_service.run_backup_snapshot(db, current_user.user_id)


@router.get("/status")
def backup_status(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return backup_service.get_backup_status(db, current_user.user_id)


@router.get("/history", response_model=list[BackupMetadataResponse])
def backup_history(
    limit: int = Query(default=50, ge=1, le=200),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return backup_service.list_backup_history(db, current_user.user_id, limit=limit)
