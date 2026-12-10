from datetime import datetime
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...schemas.backup import SyncPullResponse, SyncPushRequest, SyncPushResponse
from ...services import sync_service

router = APIRouter(prefix="/api/sync", tags=["Synchronization"])


@router.post("/push", response_model=SyncPushResponse)
def push_sync(
    payload: SyncPushRequest,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return sync_service.push_sync(db, current_user.user_id, payload)


@router.get("/pull", response_model=SyncPullResponse)
def pull_sync(
    since: datetime | None = Query(default=None),
    month_key: str | None = Query(default=None),
    vehicle_id: str | None = Query(default=None),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return sync_service.pull_sync(
        db,
        current_user.user_id,
        since=since,
        month_key=month_key,
        vehicle_id=vehicle_id,
    )


@router.get("/status")
def sync_status(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return sync_service.get_sync_status(db, current_user.user_id)
