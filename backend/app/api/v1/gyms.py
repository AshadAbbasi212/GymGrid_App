from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.core.security import hash_password
from app.db.session import get_db
from app.models.enums import RequestStatus, UserRole
from app.models.gym import Gym, GymAdmin, GymRequest
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.user import User
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.gym import (
    GymAdminCreate,
    GymAdminRead,
    GymAdminUpdate,
    GymCreate,
    GymRead,
    GymRequestProvision,
    GymRequestProvisionResponse,
    GymRequestRead,
    GymRequestUpdate,
    GymUpdate,
)
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars
from app.services.serializers import serialize_gym_admin

router = APIRouter(tags=["Gyms & Super Admin"])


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
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    search: str | None = Query(default=None),
    is_active: bool | None = Query(default=None),
    sort_by: Literal["name", "created_at", "id"] = Query(default="created_at"),
    sort_dir: Literal["asc", "desc"] = Query(default="desc"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[GymRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db)
    stmt = select(Gym)
    if scoped_gym_id is not None:
        stmt = stmt.where(Gym.id == scoped_gym_id)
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
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymRead:
    gym = Gym(
        name=payload.name.strip(),
        address=payload.address.strip(),
        contact_number=payload.contact_number.strip(),
        currency=payload.currency,
        is_active=payload.is_active,
    )
    db.add(gym)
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
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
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
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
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
        if current_user.role != UserRole.SUPER_ADMIN:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "Only super admin can change gym active status.",
                code="forbidden",
            )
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
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    gym = db.get(Gym, gym_id)
    if gym is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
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


@router.get("/gym-admins", response_model=PaginatedResponse[GymAdminRead])
def list_gym_admins(
    _current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[GymAdminRead]:
    stmt = (
        select(GymAdmin)
        .join(GymAdmin.user)
        .join(GymAdmin.gym)
        .options(selectinload(GymAdmin.user), selectinload(GymAdmin.gym))
        .order_by(GymAdmin.created_at.desc())
    )
    if gym_id is not None:
        stmt = stmt.where(GymAdmin.gym_id == gym_id)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                User.username.ilike(term),
                User.email.ilike(term),
                User.first_name.ilike(term),
                User.last_name.ilike(term),
                Gym.name.ilike(term),
            )
        )

    admins, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_gym_admin(admin) for admin in admins],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/gym-admins", response_model=GymAdminRead, status_code=status.HTTP_201_CREATED)
def create_gym_admin(
    payload: GymAdminCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymAdminRead:
    gym = db.get(Gym, payload.gym_id)
    if gym is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")

    username = payload.username.strip()
    email = payload.email.lower().strip()
    if db.scalar(select(User.id).where(func.lower(User.username) == username.lower())) is not None:
        raise AppException(status.HTTP_409_CONFLICT, "Username already exists.", code="conflict")
    if db.scalar(select(User.id).where(User.email == email)) is not None:
        raise AppException(status.HTTP_409_CONFLICT, "Email already exists.", code="conflict")

    user = User(
        username=username,
        email=email,
        hashed_password=hash_password(payload.password),
        first_name=payload.first_name.strip(),
        last_name=payload.last_name.strip(),
        phone=payload.phone.strip(),
        address=payload.address.strip(),
        role=UserRole.GYM_ADMIN,
        is_active=True,
    )
    db.add(user)
    db.flush()

    admin = GymAdmin(user_id=user.id, gym_id=gym.id)
    db.add(admin)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym.id,
        entity_type="gym_admin",
        entity_id=admin.id,
        action="create",
        summary=f"Assigned gym admin {user.username} to '{gym.name}'",
    )
    db.commit()
    db.refresh(admin)
    return serialize_gym_admin(admin)


@router.patch("/gym-admins/{admin_id}", response_model=GymAdminRead)
def update_gym_admin(
    admin_id: int,
    payload: GymAdminUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymAdminRead:
    admin = db.scalar(
        select(GymAdmin)
        .options(selectinload(GymAdmin.user), selectinload(GymAdmin.gym))
        .where(GymAdmin.id == admin_id)
    )
    if admin is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Gym admin not found.", code="gym_admin_not_found"
        )

    if payload.gym_id is not None:
        gym = db.get(Gym, payload.gym_id)
        if gym is None:
            raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
        admin.gym_id = gym.id

    user = admin.user
    if payload.first_name is not None:
        user.first_name = payload.first_name.strip()
    if payload.last_name is not None:
        user.last_name = payload.last_name.strip()
    if payload.phone is not None:
        user.phone = payload.phone.strip()
    if payload.address is not None:
        user.address = payload.address.strip()
    if payload.is_active is not None:
        user.is_active = payload.is_active
        if not payload.is_active:
            user.token_version += 1

    db.add(user)
    db.add(admin)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=admin.gym_id,
        entity_type="gym_admin",
        entity_id=admin.id,
        action="update",
        summary=f"Updated gym admin {user.username}",
        changes=payload.model_dump(exclude_none=True),
    )
    db.commit()
    db.refresh(admin)
    return serialize_gym_admin(admin)


@router.delete("/gym-admins/{admin_id}", response_model=MessageResponse)
def delete_gym_admin(
    admin_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    admin = db.get(GymAdmin, admin_id)
    if admin is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Gym admin not found.", code="gym_admin_not_found"
        )
    user = admin.user
    gym_id = admin.gym_id
    username = user.username
    db.delete(admin)
    db.delete(user)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym_id,
        entity_type="gym_admin",
        entity_id=admin_id,
        action="delete",
        summary=f"Removed gym admin {username}",
    )
    db.commit()
    return MessageResponse(message="Gym admin removed successfully.")


@router.get("/gym-requests", response_model=PaginatedResponse[GymRequestRead])
def list_gym_requests(
    _current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    request_status: RequestStatus | None = Query(default=None, alias="status"),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[GymRequestRead]:
    stmt = select(GymRequest).order_by(GymRequest.created_at.desc())
    if request_status is not None:
        stmt = stmt.where(GymRequest.status == request_status)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                GymRequest.name.ilike(term),
                GymRequest.email.ilike(term),
                GymRequest.message.ilike(term),
            )
        )

    requests, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[GymRequestRead.model_validate(r) for r in requests],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.patch("/gym-requests/{request_id}", response_model=GymRequestRead)
def update_gym_request_status(
    request_id: int,
    payload: GymRequestUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymRequestRead:
    req = db.get(GymRequest, request_id)
    if req is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Gym request not found.", code="request_not_found"
        )
    req.status = payload.status
    db.add(req)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=None,
        entity_type="gym_request",
        entity_id=req.id,
        action="update",
        summary=f"Marked gym request '{req.name}' as {payload.status.value}",
    )
    db.commit()
    db.refresh(req)
    return GymRequestRead.model_validate(req)


@router.post(
    "/gym-requests/{request_id}/provision",
    response_model=GymRequestProvisionResponse,
    status_code=status.HTTP_201_CREATED,
)
def provision_gym_from_request(
    request_id: int,
    payload: GymRequestProvision,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymRequestProvisionResponse:
    """Approve an onboarding inquiry and atomically create its Gym and GymAdmin."""
    req = db.get(GymRequest, request_id)
    if req is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Gym request not found.", code="request_not_found"
        )
    if req.status == RequestStatus.APPROVED:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "This gym request has already been approved.",
            code="already_approved",
        )

    username = payload.admin_username.strip()
    email = payload.admin_email.lower().strip()
    if db.scalar(select(User.id).where(func.lower(User.username) == username.lower())) is not None:
        raise AppException(status.HTTP_409_CONFLICT, "Username already exists.", code="conflict")
    if db.scalar(select(User.id).where(User.email == email)) is not None:
        raise AppException(status.HTTP_409_CONFLICT, "Email already exists.", code="conflict")

    gym = Gym(
        name=payload.gym_name.strip(),
        address=payload.gym_address.strip(),
        contact_number=payload.gym_contact_number.strip(),
        currency=payload.currency,
        is_active=True,
    )
    db.add(gym)
    db.flush()

    user = User(
        username=username,
        email=email,
        hashed_password=hash_password(payload.admin_password),
        first_name=payload.admin_first_name.strip(),
        last_name=payload.admin_last_name.strip(),
        phone=payload.admin_phone.strip(),
        address=payload.gym_address.strip(),
        role=UserRole.GYM_ADMIN,
        is_active=True,
    )
    db.add(user)
    db.flush()

    admin = GymAdmin(user_id=user.id, gym_id=gym.id)
    db.add(admin)
    req.status = RequestStatus.APPROVED
    db.add(req)
    db.flush()

    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym.id,
        entity_type="gym_request",
        entity_id=req.id,
        action="provision",
        summary=f"Approved & provisioned gym '{gym.name}' with admin {user.username}",
    )
    db.commit()
    db.refresh(req)
    db.refresh(gym)
    db.refresh(admin)
    return GymRequestProvisionResponse(
        request=GymRequestRead.model_validate(req),
        gym=_serialize_gym_with_counts(db, gym),
        gym_admin=serialize_gym_admin(admin),
    )
