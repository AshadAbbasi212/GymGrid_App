from datetime import timedelta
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
from app.models.coaching import Trainer
from app.models.enums import PaymentStatus, UserRole
from app.models.gym import Gym
from app.models.locker import Locker
from app.models.membership import Member
from app.models.payment import Payment
from app.models.user import User
from app.schemas.coaching import MemberAssignTrainerRequest
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.member import (
    MemberAssignPlanRequest,
    MemberCreate,
    MemberDetailRead,
    MemberRead,
    MemberUpdate,
)
from app.schemas.payment import PaymentRead
from app.services.audit_service import record_audit_log
from app.services.membership_service import (
    assign_plan_to_member,
    unassign_member_locker,
    validate_plan_belongs_to_gym,
)
from app.services.pagination import paginate_scalars
from app.services.serializers import (
    compute_end_date,
    serialize_member,
    serialize_member_detail,
    serialize_payment,
    today_utc,
)

router = APIRouter(prefix="/members", tags=["Members"])


def _load_member_or_404(db: Session, member_id: int) -> Member:
    member = db.scalar(
        select(Member)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.locker),
            selectinload(Member.assigned_trainer).selectinload(Trainer.user),
            selectinload(Member.payments).selectinload(Payment.gym),
        )
        .where(Member.id == member_id)
    )
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")
    return member


@router.get("", response_model=PaginatedResponse[MemberRead])
def list_members(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    plan_id: int | None = Query(default=None),
    member_status: Literal[
        "active", "inactive", "pending_activation", "expired", "expiring_soon"
    ] | None = Query(default=None, alias="status"),
    is_active: bool | None = Query(default=None),
    search: str | None = Query(default=None),
    sort_by: Literal["created_at", "start_date", "end_date", "name"] = Query(
        default="created_at"
    ),
    sort_dir: Literal["asc", "desc"] = Query(default="desc"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[MemberRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    today = today_utc()
    soon_cutoff = today + timedelta(days=7)

    stmt = (
        select(Member)
        .join(Member.user)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.locker),
            selectinload(Member.assigned_trainer).selectinload(Trainer.user),
            selectinload(Member.payments),
        )
    )

    if scoped_gym_id is not None:
        stmt = stmt.where(Member.gym_id == scoped_gym_id)
    if plan_id is not None:
        stmt = stmt.where(Member.membership_plan_id == plan_id)
    if is_active is not None:
        stmt = stmt.where(Member.is_active.is_(is_active))
    if member_status == "active":
        stmt = stmt.where(
            Member.is_active.is_(True),
            or_(Member.end_date.is_(None), Member.end_date >= today),
        )
    elif member_status == "inactive":
        stmt = stmt.where(Member.is_active.is_(False))
    elif member_status == "pending_activation":
        stmt = stmt.where(
            Member.is_active.is_(False),
            Member.payments.any(Payment.status == PaymentStatus.PENDING),
        )
    elif member_status == "expired":
        stmt = stmt.where(Member.end_date.is_not(None), Member.end_date < today)
    elif member_status == "expiring_soon":
        stmt = stmt.where(
            Member.end_date.is_not(None),
            Member.end_date >= today,
            Member.end_date <= soon_cutoff,
        )

    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                User.username.ilike(term),
                User.email.ilike(term),
                User.first_name.ilike(term),
                User.last_name.ilike(term),
                User.phone.ilike(term),
            )
        )

    sort_col = {
        "created_at": Member.created_at,
        "start_date": Member.start_date,
        "end_date": Member.end_date,
        "name": User.first_name,
    }[sort_by]
    stmt = stmt.order_by(sort_col.asc() if sort_dir == "asc" else sort_col.desc())

    members, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_member(m, db=db) for m in members],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("", response_model=MemberDetailRead, status_code=status.HTTP_201_CREATED)
def create_member(
    payload: MemberCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    target_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=payload.gym_id)
    if target_gym_id is None:
        raise AppException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "gym_id is required when creating a member as super admin.",
            code="gym_id_required",
        )
    if db.get(Gym, target_gym_id) is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")

    username = payload.username.strip()
    email = payload.email.lower().strip()
    if db.scalar(select(User.id).where(func.lower(User.username) == username.lower())) is not None:
        raise AppException(status.HTTP_409_CONFLICT, "Username already exists.", code="conflict")
    if db.scalar(select(User.id).where(User.email == email)) is not None:
        raise AppException(status.HTTP_409_CONFLICT, "Email already exists.", code="conflict")

    plan = None
    if payload.membership_plan_id is not None:
        plan = validate_plan_belongs_to_gym(db, payload.membership_plan_id, target_gym_id)

    locker = None
    if payload.locker_id is not None:
        locker = db.get(Locker, payload.locker_id)
        if locker is None:
            raise AppException(
                status.HTTP_404_NOT_FOUND, "Locker not found.", code="locker_not_found"
            )
        if locker.gym_id != target_gym_id:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "Selected locker belongs to a different gym.",
                code="cross_gym_assignment",
            )
        if not locker.is_available or locker.assigned_member_id is not None:
            raise AppException(
                status.HTTP_409_CONFLICT,
                "Selected locker is already assigned to another member.",
                code="locker_unavailable",
            )

    assigned_trainer_id: int | None = None
    if payload.assigned_trainer_id is not None:
        tr = db.get(Trainer, payload.assigned_trainer_id)
        if tr is None or tr.gym_id != target_gym_id:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "Selected trainer does not belong to this gym.",
                code="invalid_trainer",
            )
        assigned_trainer_id = tr.id

    user = User(
        username=username,
        email=email,
        hashed_password=hash_password(payload.password),
        first_name=payload.first_name.strip(),
        last_name=payload.last_name.strip(),
        phone=payload.phone.strip(),
        address=payload.address.strip(),
        role=UserRole.MEMBER,
        is_active=True,
    )
    db.add(user)
    db.flush()

    member = Member(
        user_id=user.id,
        gym_id=target_gym_id,
        assigned_trainer_id=assigned_trainer_id,
        is_active=payload.is_active,
        start_date=payload.start_date,
        end_date=payload.end_date,
    )
    db.add(member)
    db.flush()

    if plan is not None:
        assign_plan_to_member(
            db=db,
            member=member,
            plan=plan,
            start_date=payload.start_date,
            end_date=payload.end_date,
            is_active=payload.is_active,
            create_payment=payload.create_initial_payment,
            payment_method=payload.payment_method,
            payment_status=payload.payment_status,
            notes=f"Initial enrollment: {plan.name}",
        )

    if locker is not None:
        locker.assigned_member_id = member.id
        locker.is_available = False
        db.add(locker)

    record_audit_log(
        db,
        actor=current_user,
        gym_id=target_gym_id,
        entity_type="member",
        entity_id=member.id,
        action="create",
        summary=f"Created member {user.full_name}",
        changes={
            "plan_id": plan.id if plan else None,
            "locker_id": locker.id if locker else None,
            "is_active": member.is_active,
        },
    )
    db.commit()
    reloaded = _load_member_or_404(db, member.id)
    return serialize_member_detail(reloaded, db=db)


@router.get("/{member_id}", response_model=MemberDetailRead)
def get_member(
    member_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)
    return serialize_member_detail(member, db=db)


@router.patch("/{member_id}", response_model=MemberDetailRead)
def update_member(
    member_id: int,
    payload: MemberUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)

    user = member.user
    if payload.first_name is not None:
        user.first_name = payload.first_name.strip()
    if payload.last_name is not None:
        user.last_name = payload.last_name.strip()
    if payload.phone is not None:
        user.phone = payload.phone.strip()
    if payload.address is not None:
        user.address = payload.address.strip()

    if payload.membership_plan_id is not None:
        plan = validate_plan_belongs_to_gym(db, payload.membership_plan_id, member.gym_id)
        member.membership_plan_id = plan.id
        if payload.start_date is not None:
            member.start_date = payload.start_date
        elif member.start_date is None:
            member.start_date = today_utc()
        if payload.end_date is not None:
            member.end_date = payload.end_date
        elif member.start_date is not None:
            member.end_date = compute_end_date(member.start_date, plan.duration_in_days)
    else:
        if payload.start_date is not None:
            member.start_date = payload.start_date
        if payload.end_date is not None:
            member.end_date = payload.end_date

    if member.start_date and member.end_date and member.end_date < member.start_date:
        raise AppException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "End date cannot be earlier than start date.",
            code="invalid_date_range",
        )

    if payload.is_active is not None:
        member.is_active = payload.is_active
    if payload.assigned_trainer_id is not None:
        tr = db.get(Trainer, payload.assigned_trainer_id)
        if tr is None or tr.gym_id != member.gym_id:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "Selected trainer does not belong to this gym.",
                code="invalid_trainer",
            )
        member.assigned_trainer_id = tr.id

    db.add(user)
    db.add(member)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="member",
        entity_id=member.id,
        action="update",
        summary=f"Updated member {user.full_name}",
        changes=payload.model_dump(exclude_none=True),
    )
    db.commit()
    return serialize_member_detail(_load_member_or_404(db, member.id), db=db)


@router.post("/{member_id}/assign-plan", response_model=MemberDetailRead)
def assign_plan(
    member_id: int,
    payload: MemberAssignPlanRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)

    plan = validate_plan_belongs_to_gym(db, payload.membership_plan_id, member.gym_id)
    assign_plan_to_member(
        db=db,
        member=member,
        plan=plan,
        start_date=payload.start_date,
        end_date=payload.end_date,
        is_active=payload.is_active,
        create_payment=payload.create_payment,
        payment_method=payload.payment_method,
        payment_status=payload.payment_status,
    )
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="member",
        entity_id=member.id,
        action="assign_plan",
        summary=f"Assigned plan '{plan.name}' to {member.user.full_name}",
        changes={"plan_id": plan.id, "start_date": member.start_date, "end_date": member.end_date},
    )
    db.commit()
    return serialize_member_detail(_load_member_or_404(db, member.id), db=db)


@router.post("/{member_id}/assign-trainer", response_model=MemberDetailRead)
def assign_trainer_to_member(
    member_id: int,
    payload: MemberAssignTrainerRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)

    trainer_label = "Unassigned"
    if payload.trainer_id is not None:
        trainer = db.scalar(
            select(Trainer)
            .options(selectinload(Trainer.user))
            .where(Trainer.id == payload.trainer_id)
        )
        if trainer is None or trainer.gym_id != member.gym_id:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "Selected trainer does not belong to this gym.",
                code="invalid_trainer",
            )
        member.assigned_trainer_id = trainer.id
        trainer_label = trainer.user.full_name if trainer.user else f"Trainer #{trainer.id}"
    else:
        member.assigned_trainer_id = None

    db.add(member)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="member",
        entity_id=member.id,
        action="assign_trainer",
        summary=f"Assigned trainer '{trainer_label}' to {member.user.full_name}",
        changes={"trainer_id": member.assigned_trainer_id},
    )
    db.commit()
    return serialize_member_detail(_load_member_or_404(db, member.id), db=db)


@router.post("/{member_id}/activate", response_model=MemberRead)
def activate_member(
    member_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberRead:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)
    member.is_active = True
    db.add(member)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="member",
        entity_id=member.id,
        action="activate",
        summary=f"Activated member {member.user.full_name}",
    )
    db.commit()
    return serialize_member(_load_member_or_404(db, member.id), db=db)


@router.post("/{member_id}/deactivate", response_model=MemberRead)
def deactivate_member(
    member_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberRead:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)
    member.is_active = False
    db.add(member)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="member",
        entity_id=member.id,
        action="deactivate",
        summary=f"Deactivated member {member.user.full_name}",
    )
    db.commit()
    return serialize_member(_load_member_or_404(db, member.id), db=db)


@router.delete("/{member_id}", response_model=MessageResponse)
def delete_member(
    member_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    member = _load_member_or_404(db, member_id)
    assert_gym_access(current_user, db, member.gym_id)
    user = member.user
    unassign_member_locker(db, member.id)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="member",
        entity_id=member.id,
        action="delete",
        summary=f"Deleted member {user.full_name}",
    )
    db.delete(member)
    db.delete(user)
    db.commit()
    return MessageResponse(message="Member membership deleted successfully.")


@router.get("/{member_id}/payments", response_model=PaginatedResponse[PaymentRead])
def list_member_payments(
    member_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[PaymentRead]:
    member = db.get(Member, member_id)
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")
    assert_gym_access(current_user, db, member.gym_id)

    stmt = (
        select(Payment)
        .options(
            selectinload(Payment.gym),
            selectinload(Payment.member).selectinload(Member.user),
        )
        .where(Payment.member_id == member.id)
        .order_by(Payment.payment_date.desc(), Payment.id.desc())
    )
    payments, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_payment(p) for p in payments],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )
