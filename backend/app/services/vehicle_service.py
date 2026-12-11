from datetime import datetime, timezone
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from ..core.security import same_owner
from ..models.vehicle import Vehicle
from ..schemas.vehicle import VehicleResponse, VehicleUpsert


def list_vehicles(db: Session, user_id: str, limit: int = 100, offset: int = 0) -> list[Vehicle]:
    stmt = (
        select(Vehicle)
        .where(Vehicle.user_id == user_id, Vehicle.is_deleted.is_(False))
        .order_by(Vehicle.created_at.desc())
        .limit(limit)
        .offset(offset)
    )
    return list(db.scalars(stmt).all())


def upsert_vehicle(db: Session, user_id: str, data: VehicleUpsert) -> Vehicle:
    vid = str(data.id)
    existing = db.get(Vehicle, vid)
    now = datetime.now(timezone.utc)

    if existing is not None:
        if not same_owner(existing.user_id, user_id):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied: vehicle belongs to another user.",
            )
        existing.vehicle_number = data.vehicle_number
        existing.vehicle_name = data.vehicle_name
        existing.vehicle_type = data.vehicle_type
        existing.model = data.model
        existing.registration_date = data.registration_date
        existing.insurance_details = data.insurance_details
        existing.status = data.status
        existing.is_deleted = data.is_deleted
        existing.updated_at = data.updated_at or now
        db.commit()
        db.refresh(existing)
        return existing

    veh = Vehicle(
        id=vid,
        user_id=user_id,
        vehicle_number=data.vehicle_number,
        vehicle_name=data.vehicle_name,
        vehicle_type=data.vehicle_type,
        model=data.model,
        registration_date=data.registration_date,
        insurance_details=data.insurance_details,
        status=data.status,
        is_deleted=data.is_deleted,
        created_at=data.created_at or now,
        updated_at=data.updated_at or now,
    )
    db.add(veh)
    db.commit()
    db.refresh(veh)
    return veh


def delete_vehicle(db: Session, user_id: str, vehicle_id: str) -> VehicleResponse:
    veh = db.get(Vehicle, vehicle_id)
    if veh is None or not same_owner(veh.user_id, user_id):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Vehicle not found.")
    snapshot = VehicleResponse.model_validate(veh).model_copy(update={"is_deleted": True})
    db.delete(veh)
    db.commit()
    return snapshot
