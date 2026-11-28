from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.db.session import get_db
from app.models.enums import UserRole
from app.models.gym import Gym
from app.models.locker import Locker
from app.models.membership import Member
from app.models.user import User
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.locker import (
    LockerAssignRequest,
    LockerBulkCreate,
    LockerBulkCreateResponse,
    LockerCreate,
    LockerRead,
    LockerUpdate,
)
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars
from app.services.serializers import serialize_locker

router = APIRouter(prefix="/lockers", tags=["Lockers"])


def _load_locker_or_404(db: Session, locker_id: int) -> Locker:
    locker = db.scalar(
        select(Locker)
        .options(
            selectinload(Locker.gym),
            selectinload(Locker.assigned_member).selectinload(Member.user),
        )
        .where(Locker.id == locker_id)
    )
    if locker is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Locker not found.", code="locker_not_found")
    return locker


@router.get("", response_model=PaginatedResponse[LockerRead])
def list_lockers(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    is_available: bool | None = Query(default=None),
    search: str | None = Query(default=None),
    sort_by: Literal["locker_number", "created_at", "is_available"] = Query(
        default="locker_number"
    ),
    sort_dir: Literal["asc", "desc"] = Query(default="asc"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[LockerRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)

    stmt = select(Locker).options(
        selectinload(Locker.gym),
        selectinload(Locker.assigned_member).selectinload(Member.user),
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(Locker.gym_id == scoped_gym_id)
    if is_available is not None:
        stmt = stmt.where(Locker.is_available.is_(is_available))
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(Locker.locker_number.ilike(term))

    sort_col = {
        "locker_number": Locker.locker_number,
        "created_at": Locker.created_at,
        "is_available": Locker.is_available,
    }[sort_by]
    stmt = stmt.order_by(sort_col.asc() if sort_dir == "asc" else sort_col.desc())

    lockers, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_locker(locker) for locker in lockers],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("", response_model=LockerRead, status_code=status.HTTP_201_CREATED)
def create_locker(
    payload: LockerCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> LockerRead:
    target_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=payload.gym_id)
    if target_gym_id is None:
        raise AppException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "gym_id is required when creating a locker as super admin.",
            code="gym_id_required",
        )
    if db.get(Gym, target_gym_id) is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")

    locker_number = payload.locker_number.strip()
    existing = db.scalar(
        select(Locker.id).where(
            Locker.gym_id == target_gym_id, Locker.locker_number == locker_number
        )
    )
    if existing is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            f"Locker '{locker_number}' already exists in this gym.",
            code="locker_exists",
        )

    locker = Locker(gym_id=target_gym_id, locker_number=locker_number, is_available=True)
    db.add(locker)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=target_gym_id,
        entity_type="locker",
        entity_id=locker.id,
        action="create",
        summary=f"Created locker '{locker.locker_number}'",
    )
    db.commit()
    return serialize_locker(_load_locker_or_404(db, locker.id))


@router.post("/bulk", response_model=LockerBulkCreateResponse, status_code=status.HTTP_201_CREATED)
def bulk_create_lockers(
    payload: LockerBulkCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> LockerBulkCreateResponse:
    target_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=payload.gym_id)
    if target_gym_id is None:
        raise AppException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "gym_id is required when creating lockers as super admin.",
            code="gym_id_required",
        )
    if db.get(Gym, target_gym_id) is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")

    prefix = payload.prefix.strip()
    end_number = payload.start_number + payload.count - 1
    width = max(payload.zero_pad, len(str(end_number))) if payload.zero_pad > 0 else 0

    existing_numbers = set(
        db.scalars(select(Locker.locker_number).where(Locker.gym_id == target_gym_id)).all()
    )

    to_create: list[Locker] = []
    skipped = 0
    for num in range(payload.start_number, end_number + 1):
        num_str = str(num).zfill(width) if width > 0 else str(num)
        candidate = f"{prefix}{num_str}"[:20]
        if candidate in existing_numbers:
            skipped += 1
            continue
        existing_numbers.add(candidate)
        to_create.append(Locker(gym_id=target_gym_id, locker_number=candidate, is_available=True))

    if to_create:
        db.add_all(to_create)
        db.flush()
        record_audit_log(
            db,
            actor=current_user,
            gym_id=target_gym_id,
            entity_type="locker",
            entity_id=to_create[0].id,
            action="create",
            summary=(
                f"Bulk created {len(to_create)} locker(s) "
                f"({to_create[0].locker_number} to {to_create[-1].locker_number})"
            ),
            changes={
                "created_count": len(to_create),
                "skipped_count": skipped,
                "first": to_create[0].locker_number,
                "last": to_create[-1].locker_number,
            },
        )
        db.commit()

    return LockerBulkCreateResponse(
        created_count=len(to_create),
        skipped_count=skipped,
        first_locker_number=to_create[0].locker_number if to_create else None,
        last_locker_number=to_create[-1].locker_number if to_create else None,
        message=(
            f"Created {len(to_create)} locker(s)"
            + (f" ({skipped} existing skipped)" if skipped else "")
            + "."
        ),
        created_lockers=[
            serialize_locker(_load_locker_or_404(db, loc.id)) for loc in to_create[:25]
        ],
    )


@router.patch("/{locker_id}", response_model=LockerRead)
def update_locker(
    locker_id: int,
    payload: LockerUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> LockerRead:
    locker = _load_locker_or_404(db, locker_id)
    assert_gym_access(current_user, db, locker.gym_id)

    new_number = payload.locker_number.strip()
    duplicate = db.scalar(
        select(Locker.id).where(
            Locker.gym_id == locker.gym_id,
            Locker.locker_number == new_number,
            Locker.id != locker.id,
        )
    )
    if duplicate is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            f"Locker '{new_number}' already exists in this gym.",
            code="locker_exists",
        )

    locker.locker_number = new_number
    db.add(locker)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=locker.gym_id,
        entity_type="locker",
        entity_id=locker.id,
        action="update",
        summary=f"Renamed locker #{locker.id} to '{new_number}'",
    )
    db.commit()
    return serialize_locker(_load_locker_or_404(db, locker.id))


@router.post("/{locker_id}/assign", response_model=LockerRead)
def assign_locker(
    locker_id: int,
    payload: LockerAssignRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> LockerRead:
    locker = _load_locker_or_404(db, locker_id)
    assert_gym_access(current_user, db, locker.gym_id)

    if not locker.is_available or locker.assigned_member_id is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "Locker is already assigned to a member.",
            code="locker_unavailable",
        )

    member = db.scalar(
        select(Member).options(selectinload(Member.user)).where(Member.id == payload.member_id)
    )
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")
    assert_gym_access(current_user, db, member.gym_id)
    if member.gym_id != locker.gym_id:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "Cannot assign a locker to a member from a different gym.",
            code="cross_gym_assignment",
        )

    existing_member_locker = db.scalar(
        select(Locker).where(Locker.assigned_member_id == member.id)
    )
    if existing_member_locker is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            f"Member already has locker {existing_member_locker.locker_number}. Unassign it first.",
            code="member_has_locker",
        )

    locker.assigned_member_id = member.id
    locker.is_available = False
    db.add(locker)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=locker.gym_id,
        entity_type="locker",
        entity_id=locker.id,
        action="assign",
        summary=f"Assigned locker '{locker.locker_number}' to {member.user.full_name}",
        changes={"member_id": member.id},
    )
    db.commit()
    return serialize_locker(_load_locker_or_404(db, locker.id))


@router.post("/{locker_id}/unassign", response_model=LockerRead)
def unassign_locker(
    locker_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> LockerRead:
    locker = _load_locker_or_404(db, locker_id)
    assert_gym_access(current_user, db, locker.gym_id)

    if locker.is_available and locker.assigned_member_id is None:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "Locker is not currently assigned.",
            code="locker_not_assigned",
        )

    prev_member_id = locker.assigned_member_id
    locker.assigned_member_id = None
    locker.is_available = True
    db.add(locker)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=locker.gym_id,
        entity_type="locker",
        entity_id=locker.id,
        action="unassign",
        summary=f"Released locker '{locker.locker_number}'",
        changes={"previous_member_id": prev_member_id},
    )
    db.commit()
    return serialize_locker(_load_locker_or_404(db, locker.id))


@router.delete("/{locker_id}", response_model=MessageResponse)
def delete_locker(
    locker_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    locker = _load_locker_or_404(db, locker_id)
    assert_gym_access(current_user, db, locker.gym_id)

    if locker.assigned_member_id is not None or not locker.is_available:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "Cannot delete an assigned locker. Please unassign it first.",
            code="locker_assigned",
        )

    record_audit_log(
        db,
        actor=current_user,
        gym_id=locker.gym_id,
        entity_type="locker",
        entity_id=locker.id,
        action="delete",
        summary=f"Deleted locker '{locker.locker_number}'",
    )
    db.delete(locker)
    db.commit()
    return MessageResponse(message="Locker deleted successfully.")
