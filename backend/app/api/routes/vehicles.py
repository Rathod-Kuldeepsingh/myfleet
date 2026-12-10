from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...schemas.vehicle import VehicleBase, VehicleResponse, VehicleUpsert
from ...services import vehicle_service

router = APIRouter(prefix="/api/vehicles", tags=["Vehicles"])


@router.post("", response_model=VehicleResponse, status_code=status.HTTP_201_CREATED)
def create_or_upsert_vehicle(
    payload: VehicleUpsert,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return vehicle_service.upsert_vehicle(db, current_user.user_id, payload)


@router.get("", response_model=list[VehicleResponse])
def get_vehicles(
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return vehicle_service.list_vehicles(db, current_user.user_id, limit=limit, offset=offset)


@router.put("/{vehicle_id}", response_model=VehicleResponse)
def update_vehicle(
    vehicle_id: str,
    payload: VehicleBase,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    from uuid import UUID
    upsert_data = VehicleUpsert(id=UUID(vehicle_id), **payload.model_dump())
    return vehicle_service.upsert_vehicle(db, current_user.user_id, upsert_data)


@router.delete("/{vehicle_id}", response_model=VehicleResponse)
def delete_vehicle(
    vehicle_id: str,
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    return vehicle_service.delete_vehicle(db, current_user.user_id, vehicle_id)
