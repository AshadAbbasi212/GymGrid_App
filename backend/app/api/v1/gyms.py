from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.dependencies import (
    assert_gym_access,
    require_role,
)
from app.core.errors import AppException
from app.db.session import get_db
from app.models.enums import UserRole
from app.models.gym import Gym, GymAdmin
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.user import User
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.gym import (
    GymCreate,
    GymRead,
    GymUpdate,
)
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars

router = APIRouter(tags=["Gyms"])


def _serialize_gym_with_counts(db: Session, gym: Gym) -> GymRead:
    member_count = int(
        db.scalar(select(func.count(Member.id)).where(Member.gym_id == gym.id)) or 0
    )
    plan_count = int(
        db.scalar(select(func.count(MembershipPlan.id)).where(MembershipPlan.gym_id == gym.id))
        or 0
    )
    locker_count = int(
        db.scalar(select(func.count(Locker.id)).where(Locker.gym_id == gym.id)) or 0
    )
    admin_count = int(
        db.scalar(select(func.count(GymAdmin.id)).where(GymAdmin.gym_id == gym.id)) or 0
    )
    return GymRead(
        id=gym.id,
        name=gym.name,
        address=gym.address,
        contact_number=gym.contact_number,
        currency=gym.currency,
        is_active=gym.is_active,
        created_at=gym.created_at,
        updated_at=gym.updated_at,
        member_count=member_count,
        plan_count=plan_count,
        locker_count=locker_count,
        admin_count=admin_count,
    )


@router.get("/gyms", response_model=PaginatedResponse[GymRead])
def list_gyms(
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    search: str | None = Query(default=None),
    is_active: bool | None = Query(default=None),
    sort_by: Literal["name", "created_at", "id"] = Query(default="created_at"),
    sort_dir: Literal["asc", "desc"] = Query(default="desc"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[GymRead]:
    scoped_gym_id = db.scalar(select(GymAdmin.gym_id).where(GymAdmin.user_id == current_user.id))
    if scoped_gym_id is None:
        return PaginatedResponse(items=[], total=0, page=page, page_size=page_size, total_pages=1)

    stmt = select(Gym).where(Gym.id == scoped_gym_id)
    if is_active is not None:
        stmt = stmt.where(Gym.is_active.is_(is_active))
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(or_(Gym.name.ilike(term), Gym.address.ilike(term)))

    sort_col = {"name": Gym.name, "created_at": Gym.created_at, "id": Gym.id}[sort_by]
    stmt = stmt.order_by(sort_col.asc() if sort_dir == "asc" else sort_col.desc())

    gyms, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_gym_with_counts(db, gym) for gym in gyms],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/gyms", response_model=GymRead, status_code=status.HTTP_201_CREATED)
def create_gym(
    payload: GymCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymRead:
    existing_admin = db.scalar(select(GymAdmin).where(GymAdmin.user_id == current_user.id))
    if existing_admin is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "You already own a gym. Each admin can create and manage one gym.",
            code="gym_already_exists",
        )

    gym = Gym(
        name=payload.name.strip(),
        address=payload.address.strip(),
        contact_number=payload.contact_number.strip(),
        currency=payload.currency,
        is_active=payload.is_active,
    )
    db.add(gym)
    db.flush()

    db.add(GymAdmin(user_id=current_user.id, gym_id=gym.id))
    db.flush()

    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym.id,
        entity_type="gym",
        entity_id=gym.id,
        action="create",
        summary=f"Created gym '{gym.name}' ({gym.currency})",
    )
    db.commit()
    db.refresh(gym)
    return _serialize_gym_with_counts(db, gym)


@router.get("/gyms/{gym_id}", response_model=GymRead)
def get_gym(
    gym_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymRead:
    gym = db.get(Gym, gym_id)
    if gym is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
    assert_gym_access(current_user, db, gym.id)
    return _serialize_gym_with_counts(db, gym)


@router.patch("/gyms/{gym_id}", response_model=GymRead)
def update_gym(
    gym_id: int,
    payload: GymUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymRead:
    gym = db.get(Gym, gym_id)
    if gym is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
    assert_gym_access(current_user, db, gym.id)

    if payload.name is not None:
        gym.name = payload.name.strip()
    if payload.address is not None:
        gym.address = payload.address.strip()
    if payload.contact_number is not None:
        gym.contact_number = payload.contact_number.strip()
    if payload.currency is not None:
        gym.currency = payload.currency
    if payload.is_active is not None:
        gym.is_active = payload.is_active

    db.add(gym)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym.id,
        entity_type="gym",
        entity_id=gym.id,
        action="update",
        summary=f"Updated gym '{gym.name}'",
        changes=payload.model_dump(exclude_none=True),
    )
    db.commit()
    db.refresh(gym)
    return _serialize_gym_with_counts(db, gym)


@router.delete("/gyms/{gym_id}", response_model=MessageResponse)
def delete_gym(
    gym_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    gym = db.get(Gym, gym_id)
    if gym is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
    assert_gym_access(current_user, db, gym.id)
    gym_name = gym.name
    db.delete(gym)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=None,
        entity_type="gym",
        entity_id=gym_id,
        action="delete",
        summary=f"Deleted gym '{gym_name}'",
    )
    db.commit()
    return MessageResponse(message="Gym deleted successfully.")
