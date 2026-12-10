from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from ...core.dependencies import get_current_user, get_db_session
from ...core.security import AuthenticatedUser
from ...models.user import UserProfile

router = APIRouter(prefix="/api/auth", tags=["Authentication"])


@router.get("/me")
def get_me(
    current_user: AuthenticatedUser = Depends(get_current_user),
    db: Session = Depends(get_db_session),
):
    profile = db.get(UserProfile, current_user.user_id)
    if profile is None and current_user.email:
        profile = UserProfile(
            id=current_user.user_id,
            email=current_user.email,
            full_name="Fleet Manager",
        )
        db.add(profile)
        db.commit()
        db.refresh(profile)

    return {
        "user_id": current_user.user_id,
        "email": profile.email if profile else current_user.email,
        "full_name": profile.full_name if profile else None,
        "company_name": profile.company_name if profile else None,
        "cloud_quota_bytes": profile.cloud_quota_bytes if profile else 524288000,
    }
