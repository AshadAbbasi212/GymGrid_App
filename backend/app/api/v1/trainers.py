from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Body, Depends, Query, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    get_current_user,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.core.security import hash_password
from app.db.session import get_db
from app.models.coaching import (
    MemberBodyProfile,
    Trainer,
    TrainerAvailability,
    TrainerBooking,
    WorkoutLog,
)
from app.models.enums import BookingStatus, UserRole
from app.models.gym import Gym
from app.models.membership import Member
from app.models.user import User
from app.schemas.coaching import (
    BodyProfileRead,
    TrainerAvailabilityCreate,
    TrainerAvailabilityRead,
    TrainerBookingCreate,
    TrainerBookingRead,
    TrainerBookingUpdate,
    TrainerCreate,
    TrainerMemberProgressRead,
    TrainerPortalRead,
    TrainerRead,
    TrainerUpdate,
    WorkoutLogRead,
)
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.member import MemberRead
from app.schemas.operations import (
    InAppNotificationRead,
    InAppNotificationsResponse,
    NotificationMarkReadRequest,
)
from app.services.ai_fitness_service import compute_fitness_stats
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars
from app.services.serializers import serialize_member, today_utc

router = APIRouter(prefix="/trainers", tags=["Trainers & Coaching"])


def _load_trainer_or_404(db: Session, trainer_id: int) -> Trainer:
    trainer = db.scalar(
        select(Trainer)
        .options(
            selectinload(Trainer.user),
            selectinload(Trainer.gym),
            selectinload(Trainer.availabilities),
        )
        .where(Trainer.id == trainer_id)
    )
    if trainer is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Trainer not found.", code="trainer_not_found"
        )
    return trainer


def _get_trainer_for_user(db: Session, user_id: int) -> Trainer:
    trainer = db.scalar(
        select(Trainer)
        .options(
            selectinload(Trainer.user),
            selectinload(Trainer.gym),
            selectinload(Trainer.availabilities),
        )
        .where(Trainer.user_id == user_id)
    )
    if trainer is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND,
            "Trainer profile not found for this account.",
            code="trainer_not_found",
        )
    return trainer


def _time_to_minutes(hhmm: str) -> int:
    hours, mins = hhmm.split(":")
    return int(hours) * 60 + int(mins)


def _serialize_trainer(db: Session, trainer: Trainer) -> TrainerRead:
    assigned_count = int(
        db.scalar(
            select(func.count(Member.id)).where(Member.assigned_trainer_id == trainer.id)
        )
        or 0
    )
    sorted_avail = sorted(
        trainer.availabilities, key=lambda a: (a.day_of_week, a.start_time, a.id)
    )
    return TrainerRead(
        id=trainer.id,
        user_id=trainer.user_id,
        gym_id=trainer.gym_id,
        gym_name=trainer.gym.name if trainer.gym else f"Gym #{trainer.gym_id}",
        gym_currency=trainer.gym.currency if trainer.gym else "USD",
        username=trainer.user.username,
        email=trainer.user.email,
        first_name=trainer.user.first_name,
        last_name=trainer.user.last_name,
        full_name=trainer.user.full_name,
        phone=trainer.user.phone,
        specialty=trainer.specialty,
        bio=trainer.bio,
        hourly_rate=trainer.hourly_rate,
        experience_years=trainer.experience_years,
        is_available_for_booking=trainer.is_available_for_booking,
        is_active=trainer.user.is_active,
        assigned_members_count=assigned_count,
        availabilities=[TrainerAvailabilityRead.model_validate(a) for a in sorted_avail],
        created_at=trainer.created_at,
    )


def _serialize_booking(booking: TrainerBooking) -> TrainerBookingRead:
    tr_name = (
        booking.trainer.user.full_name
        if booking.trainer and booking.trainer.user
        else f"Trainer #{booking.trainer_id}"
    )
    mem_name = (
        booking.member.user.full_name
        if booking.member and booking.member.user
        else f"Member #{booking.member_id}"
    )
    return TrainerBookingRead(
        id=booking.id,
        gym_id=booking.gym_id,
        trainer_id=booking.trainer_id,
        trainer_name=tr_name,
        trainer_specialty=booking.trainer.specialty if booking.trainer else "",
        member_id=booking.member_id,
        member_name=mem_name,
        member_email=booking.member.user.email if booking.member and booking.member.user else "",
        session_date=booking.session_date,
        start_time=booking.start_time,
        duration_minutes=booking.duration_minutes,
        status=booking.status,
        goal_notes=booking.goal_notes,
        trainer_notes=booking.trainer_notes,
        created_at=booking.created_at,
        updated_at=booking.updated_at,
    )


@router.get("/me", response_model=TrainerPortalRead)
def get_my_trainer_portal(
    current_user: Annotated[User, Depends(require_role(UserRole.TRAINER))],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerPortalRead:
    trainer = _get_trainer_for_user(db, current_user.id)
    assigned_count = int(
        db.scalar(select(func.count(Member.id)).where(Member.assigned_trainer_id == trainer.id))
        or 0
    )
    pending_count = int(
        db.scalar(
            select(func.count(TrainerBooking.id)).where(
                TrainerBooking.trainer_id == trainer.id,
                TrainerBooking.status == BookingStatus.PENDING,
            )
        )
        or 0
    )
    confirmed_count = int(
        db.scalar(
            select(func.count(TrainerBooking.id)).where(
                TrainerBooking.trainer_id == trainer.id,
                TrainerBooking.status == BookingStatus.CONFIRMED,
            )
        )
        or 0
    )
    return TrainerPortalRead(
        trainer=_serialize_trainer(db, trainer),
        assigned_members_count=assigned_count,
        pending_bookings_count=pending_count,
        confirmed_bookings_count=confirmed_count,
    )


@router.get("/me/notifications", response_model=InAppNotificationsResponse)
def get_trainer_notifications(
    current_user: Annotated[User, Depends(require_role(UserRole.TRAINER))],
    db: Annotated[Session, Depends(get_db)],
    limit: int = Query(default=20, ge=1, le=50),
) -> InAppNotificationsResponse:
    trainer = _get_trainer_for_user(db, current_user.id)
    bookings = list(
        db.scalars(
            select(TrainerBooking)
            .options(
                selectinload(TrainerBooking.gym),
                selectinload(TrainerBooking.member).selectinload(Member.user),
            )
            .where(TrainerBooking.trainer_id == trainer.id)
            .order_by(TrainerBooking.created_at.desc())
            .limit(limit)
        ).all()
    )
    unread_count = sum(1 for b in bookings if not b.is_read_by_trainer)
    items = []
    for b in bookings:
        m_name = (
            b.member.user.full_name
            if b.member and b.member.user
            else f"Member #{b.member_id}"
        )
        items.append(
            InAppNotificationRead(
                id=b.id,
                reminder_type="new_booking",
                member_id=b.member_id,
                member_name=m_name,
                gym_id=b.gym_id,
                gym_name=b.gym.name if b.gym else "",
                title=f"Session Request — {m_name}",
                message=(
                    f"{b.session_date.isoformat()} at {b.start_time} "
                    f"({b.duration_minutes}m) · Status: {b.status.value}"
                ),
                is_read=b.is_read_by_trainer,
                sent_at=b.created_at,
                action_href="/trainer",
            )
        )
    return InAppNotificationsResponse(unread_count=unread_count, items=items)


@router.post("/me/notifications/read", response_model=MessageResponse)
def mark_trainer_notifications_read(
    current_user: Annotated[User, Depends(require_role(UserRole.TRAINER))],
    db: Annotated[Session, Depends(get_db)],
    payload: Annotated[NotificationMarkReadRequest | None, Body()] = None,
) -> MessageResponse:
    trainer = _get_trainer_for_user(db, current_user.id)
    stmt = select(TrainerBooking).where(
        TrainerBooking.trainer_id == trainer.id,
        TrainerBooking.is_read_by_trainer.is_(False),
    )
    if payload and payload.notification_id is not None:
        stmt = stmt.where(TrainerBooking.id == payload.notification_id)
    rows = list(db.scalars(stmt).all())
    for row in rows:
        row.is_read_by_trainer = True
        db.add(row)
    db.commit()
    return MessageResponse(message=f"Marked {len(rows)} booking notification(s) as read.")


@router.get("/members", response_model=PaginatedResponse[MemberRead])
def list_trainer_assigned_members(
    current_user: Annotated[User, Depends(require_role(UserRole.TRAINER))],
    db: Annotated[Session, Depends(get_db)],
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[MemberRead]:
    trainer = _get_trainer_for_user(db, current_user.id)
    stmt = (
        select(Member)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.locker),
            selectinload(Member.assigned_trainer).selectinload(Trainer.user),
            selectinload(Member.payments),
        )
        .where(Member.assigned_trainer_id == trainer.id)
        .order_by(Member.created_at.desc())
    )
    members, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_member(m, db=db) for m in members],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.get("/members/{member_id}/progress", response_model=TrainerMemberProgressRead)
def get_member_progress_for_trainer(
    member_id: int,
    current_user: Annotated[
        User,
        Depends(require_role(UserRole.TRAINER, UserRole.GYM_ADMIN, UserRole.SUPER_ADMIN)),
    ],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerMemberProgressRead:
    member = db.scalar(
        select(Member)
        .options(selectinload(Member.user), selectinload(Member.membership_plan))
        .where(Member.id == member_id)
    )
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")

    if current_user.role == UserRole.TRAINER:
        trainer = _get_trainer_for_user(db, current_user.id)
        if member.gym_id != trainer.gym_id:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "Cannot inspect a member from another gym.",
                code="cross_gym_forbidden",
            )
        has_booking = (
            db.scalar(
                select(TrainerBooking.id).where(
                    TrainerBooking.trainer_id == trainer.id,
                    TrainerBooking.member_id == member.id,
                )
            )
            is not None
        )
        if member.assigned_trainer_id != trainer.id and not has_booking:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "Access restricted to your assigned or booked members.",
                code="forbidden",
            )
    else:
        assert_gym_access(current_user, db, member.gym_id)

    profile = db.scalar(select(MemberBodyProfile).where(MemberBodyProfile.member_id == member.id))
    logs = list(
        db.scalars(
            select(WorkoutLog)
            .where(WorkoutLog.member_id == member.id)
            .order_by(WorkoutLog.workout_date.desc(), WorkoutLog.id.desc())
            .limit(25)
        ).all()
    )
    return TrainerMemberProgressRead(
        member_id=member.id,
        member_name=member.user.full_name,
        member_email=member.user.email,
        plan_name=member.membership_plan.name if member.membership_plan else None,
        body_profile=BodyProfileRead.model_validate(profile) if profile else None,
        recent_workouts=[WorkoutLogRead.model_validate(w) for w in logs[:12]],
        stats=compute_fitness_stats(logs),
    )


@router.get("", response_model=PaginatedResponse[TrainerRead])
def list_trainers(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    available_only: bool | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=24, ge=1, le=100),
) -> PaginatedResponse[TrainerRead]:
    effective_available: bool | None = None
    if current_user.role == UserRole.MEMBER:
        member = db.scalar(select(Member).where(Member.user_id == current_user.id))
        if member is None:
            return PaginatedResponse(
                items=[], total=0, page=page, page_size=page_size, total_pages=1
            )
        scoped_gym_id: int | None = member.gym_id
        effective_available = True if available_only is None else available_only
    elif current_user.role == UserRole.TRAINER:
        tr = _get_trainer_for_user(db, current_user.id)
        scoped_gym_id = tr.gym_id
        effective_available = available_only
    else:
        scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
        effective_available = available_only

    stmt = (
        select(Trainer)
        .join(Trainer.user)
        .options(
            selectinload(Trainer.user),
            selectinload(Trainer.gym),
            selectinload(Trainer.availabilities),
        )
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(Trainer.gym_id == scoped_gym_id)
    if effective_available is True:
        stmt = stmt.where(Trainer.is_available_for_booking.is_(True), User.is_active.is_(True))
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                User.first_name.ilike(term),
                User.last_name.ilike(term),
                User.email.ilike(term),
                Trainer.specialty.ilike(term),
            )
        )

    stmt = stmt.order_by(User.first_name.asc(), Trainer.id.asc())
    rows, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_trainer(db, t) for t in rows],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("", response_model=TrainerRead, status_code=status.HTTP_201_CREATED)
def create_trainer(
    payload: TrainerCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerRead:
    target_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=payload.gym_id)
    if target_gym_id is None:
        raise AppException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "gym_id is required when creating a trainer as super admin.",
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

    user = User(
        username=username,
        email=email,
        hashed_password=hash_password(payload.password),
        first_name=payload.first_name.strip(),
        last_name=payload.last_name.strip(),
        phone=payload.phone.strip(),
        role=UserRole.TRAINER,
        is_active=True,
    )
    db.add(user)
    db.flush()

    trainer = Trainer(
        user_id=user.id,
        gym_id=target_gym_id,
        specialty=payload.specialty.strip(),
        bio=payload.bio.strip() if payload.bio else None,
        hourly_rate=payload.hourly_rate,
        experience_years=payload.experience_years,
        is_available_for_booking=payload.is_available_for_booking,
    )
    db.add(trainer)
    db.flush()

    if payload.seed_default_availability:
        for day in range(5):
            db.add(
                TrainerAvailability(
                    trainer_id=trainer.id,
                    gym_id=target_gym_id,
                    day_of_week=day,
                    start_time="09:00",
                    end_time="17:00",
                    is_active=True,
                )
            )

    record_audit_log(
        db,
        actor=current_user,
        gym_id=target_gym_id,
        entity_type="trainer",
        entity_id=trainer.id,
        action="create",
        summary=f"Added trainer {user.full_name} ({trainer.specialty})",
    )
    db.commit()
    return _serialize_trainer(db, _load_trainer_or_404(db, trainer.id))


@router.patch("/{trainer_id}", response_model=TrainerRead)
def update_trainer(
    trainer_id: int,
    payload: TrainerUpdate,
    current_user: Annotated[
        User,
        Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN, UserRole.TRAINER)),
    ],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerRead:
    trainer = _load_trainer_or_404(db, trainer_id)
    if current_user.role == UserRole.TRAINER:
        if trainer.user_id != current_user.id:
            raise AppException(status.HTTP_403_FORBIDDEN, "Access denied.", code="forbidden")
    else:
        assert_gym_access(current_user, db, trainer.gym_id)

    if payload.first_name is not None:
        trainer.user.first_name = payload.first_name.strip()
    if payload.last_name is not None:
        trainer.user.last_name = payload.last_name.strip()
    if payload.phone is not None:
        trainer.user.phone = payload.phone.strip()
    if payload.is_active is not None and current_user.role != UserRole.TRAINER:
        trainer.user.is_active = payload.is_active
        if not payload.is_active:
            trainer.user.token_version += 1
    if payload.specialty is not None:
        trainer.specialty = payload.specialty.strip()
    if payload.bio is not None:
        trainer.bio = payload.bio.strip() or None
    if payload.hourly_rate is not None:
        trainer.hourly_rate = payload.hourly_rate
    if payload.experience_years is not None:
        trainer.experience_years = payload.experience_years
    if payload.is_available_for_booking is not None:
        trainer.is_available_for_booking = payload.is_available_for_booking

    db.add(trainer.user)
    db.add(trainer)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=trainer.gym_id,
        entity_type="trainer",
        entity_id=trainer.id,
        action="update",
        summary=f"Updated trainer {trainer.user.full_name}",
    )
    db.commit()
    return _serialize_trainer(db, _load_trainer_or_404(db, trainer.id))


@router.delete("/{trainer_id}", response_model=MessageResponse)
def delete_trainer(
    trainer_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    trainer = _load_trainer_or_404(db, trainer_id)
    assert_gym_access(current_user, db, trainer.gym_id)
    name = trainer.user.full_name
    gym_id = trainer.gym_id
    user = trainer.user
    db.delete(trainer)
    db.flush()
    if user is not None:
        db.delete(user)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym_id,
        entity_type="trainer",
        entity_id=trainer_id,
        action="delete",
        summary=f"Removed trainer {name}",
    )
    db.commit()
    return MessageResponse(message="Trainer deleted.")


@router.post(
    "/{trainer_id}/availability",
    response_model=TrainerAvailabilityRead,
    status_code=status.HTTP_201_CREATED,
)
def add_trainer_availability(
    trainer_id: int,
    payload: TrainerAvailabilityCreate,
    current_user: Annotated[
        User,
        Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN, UserRole.TRAINER)),
    ],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerAvailabilityRead:
    trainer = _load_trainer_or_404(db, trainer_id)
    if current_user.role == UserRole.TRAINER:
        if trainer.user_id != current_user.id:
            raise AppException(status.HTTP_403_FORBIDDEN, "Access denied.", code="forbidden")
    else:
        assert_gym_access(current_user, db, trainer.gym_id)

    if payload.end_time <= payload.start_time:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "End time must be after start time.",
            code="invalid_time_range",
        )

    slot = TrainerAvailability(
        trainer_id=trainer.id,
        gym_id=trainer.gym_id,
        day_of_week=payload.day_of_week,
        start_time=payload.start_time,
        end_time=payload.end_time,
        is_active=payload.is_active,
    )
    db.add(slot)
    db.commit()
    db.refresh(slot)
    return TrainerAvailabilityRead.model_validate(slot)


@router.delete("/availability/{slot_id}", response_model=MessageResponse)
def delete_trainer_availability(
    slot_id: int,
    current_user: Annotated[
        User,
        Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN, UserRole.TRAINER)),
    ],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    slot = db.get(TrainerAvailability, slot_id)
    if slot is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Availability slot not found.", code="slot_not_found"
        )
    trainer = _load_trainer_or_404(db, slot.trainer_id)
    if current_user.role == UserRole.TRAINER:
        if trainer.user_id != current_user.id:
            raise AppException(status.HTTP_403_FORBIDDEN, "Access denied.", code="forbidden")
    else:
        assert_gym_access(current_user, db, trainer.gym_id)
    db.delete(slot)
    db.commit()
    return MessageResponse(message="Availability slot removed.")


@router.get("/bookings", response_model=PaginatedResponse[TrainerBookingRead])
def list_trainer_bookings(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    trainer_id: int | None = Query(default=None),
    booking_status: BookingStatus | None = Query(default=None, alias="status"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[TrainerBookingRead]:
    stmt = select(TrainerBooking).options(
        selectinload(TrainerBooking.trainer).selectinload(Trainer.user),
        selectinload(TrainerBooking.member).selectinload(Member.user),
    )

    if current_user.role == UserRole.MEMBER:
        member = db.scalar(select(Member).where(Member.user_id == current_user.id))
        if member is None:
            return PaginatedResponse(
                items=[], total=0, page=page, page_size=page_size, total_pages=1
            )
        stmt = stmt.where(TrainerBooking.member_id == member.id)
    elif current_user.role == UserRole.TRAINER:
        tr = _get_trainer_for_user(db, current_user.id)
        stmt = stmt.where(TrainerBooking.trainer_id == tr.id)
    else:
        scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
        if scoped_gym_id is not None:
            stmt = stmt.where(TrainerBooking.gym_id == scoped_gym_id)
        if trainer_id is not None:
            stmt = stmt.where(TrainerBooking.trainer_id == trainer_id)

    if booking_status is not None:
        stmt = stmt.where(TrainerBooking.status == booking_status)

    stmt = stmt.order_by(TrainerBooking.session_date.desc(), TrainerBooking.start_time.desc())
    rows, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_booking(b) for b in rows],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/bookings", response_model=TrainerBookingRead, status_code=status.HTTP_201_CREATED)
def create_trainer_booking(
    payload: TrainerBookingCreate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerBookingRead:
    trainer = _load_trainer_or_404(db, payload.trainer_id)
    if trainer.gym and not trainer.gym.is_active:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "This gym is currently inactive.",
            code="gym_inactive",
        )
    if not trainer.is_available_for_booking or not trainer.user.is_active:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "This trainer is currently not accepting new bookings.",
            code="trainer_unavailable",
        )

    if current_user.role == UserRole.MEMBER:
        member = db.scalar(
            select(Member)
            .options(selectinload(Member.user))
            .where(Member.user_id == current_user.id)
        )
        if member is None:
            raise AppException(
                status.HTTP_404_NOT_FOUND,
                "Member onboarding required.",
                code="member_not_onboarded",
            )
        if member.gym_id != trainer.gym_id:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "You can only book trainers at your own gym.",
                code="cross_gym_forbidden",
            )
    elif current_user.role in (UserRole.GYM_ADMIN, UserRole.SUPER_ADMIN):
        assert_gym_access(current_user, db, trainer.gym_id)
        if payload.member_id is None:
            raise AppException(
                status.HTTP_422_UNPROCESSABLE_ENTITY,
                "member_id is required.",
                code="member_id_required",
            )
        member = db.scalar(
            select(Member).options(selectinload(Member.user)).where(Member.id == payload.member_id)
        )
        if member is None or member.gym_id != trainer.gym_id:
            raise AppException(
                status.HTTP_404_NOT_FOUND, "Member not found in this gym.", code="member_not_found"
            )
    else:
        raise AppException(status.HTTP_403_FORBIDDEN, "Not allowed.", code="forbidden")

    if payload.session_date < today_utc():
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "Session date cannot be in the past.",
            code="past_session_date",
        )

    req_start = _time_to_minutes(payload.start_time)
    req_end = req_start + payload.duration_minutes

    active_slots = [s for s in trainer.availabilities if s.is_active]
    if active_slots:
        weekday = payload.session_date.weekday()
        matches_slot = any(
            s.day_of_week == weekday
            and _time_to_minutes(s.start_time) <= req_start
            and req_end <= _time_to_minutes(s.end_time)
            for s in active_slots
        )
        if not matches_slot:
            raise AppException(
                status.HTTP_409_CONFLICT,
                "Trainer is not available at the requested day/time window.",
                code="outside_availability",
            )

    existing_bookings = list(
        db.scalars(
            select(TrainerBooking).where(
                TrainerBooking.trainer_id == trainer.id,
                TrainerBooking.session_date == payload.session_date,
                TrainerBooking.status.in_([BookingStatus.PENDING, BookingStatus.CONFIRMED]),
            )
        ).all()
    )
    for existing in existing_bookings:
        ex_start = _time_to_minutes(existing.start_time)
        ex_end = ex_start + existing.duration_minutes
        if req_start < ex_end and ex_start < req_end:
            raise AppException(
                status.HTTP_409_CONFLICT,
                "This trainer already has a booking overlapping that date and time slot.",
                code="slot_already_booked",
            )

    booking = TrainerBooking(
        gym_id=trainer.gym_id,
        trainer_id=trainer.id,
        member_id=member.id,
        session_date=payload.session_date,
        start_time=payload.start_time,
        duration_minutes=payload.duration_minutes,
        status=BookingStatus.PENDING,
        goal_notes=payload.goal_notes.strip() if payload.goal_notes else None,
        is_read_by_trainer=False,
        is_read_by_member=True,
    )
    db.add(booking)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=trainer.gym_id,
        entity_type="trainer_booking",
        entity_id=booking.id,
        action="create",
        summary=(
            f"Booked {trainer.user.full_name} for {member.user.full_name} "
            f"on {booking.session_date.isoformat()} at {booking.start_time}"
        ),
    )
    db.commit()

    reloaded = db.scalar(
        select(TrainerBooking)
        .options(
            selectinload(TrainerBooking.trainer).selectinload(Trainer.user),
            selectinload(TrainerBooking.member).selectinload(Member.user),
        )
        .where(TrainerBooking.id == booking.id)
    )
    assert reloaded is not None
    return _serialize_booking(reloaded)


@router.patch("/bookings/{booking_id}", response_model=TrainerBookingRead)
def update_trainer_booking(
    booking_id: int,
    payload: TrainerBookingUpdate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> TrainerBookingRead:
    booking = db.scalar(
        select(TrainerBooking)
        .options(
            selectinload(TrainerBooking.trainer).selectinload(Trainer.user),
            selectinload(TrainerBooking.member).selectinload(Member.user),
        )
        .where(TrainerBooking.id == booking_id)
    )
    if booking is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Booking not found.", code="booking_not_found"
        )

    if current_user.role == UserRole.MEMBER:
        member = db.scalar(select(Member).where(Member.user_id == current_user.id))
        if member is None or booking.member_id != member.id:
            raise AppException(status.HTTP_403_FORBIDDEN, "Access denied.", code="forbidden")
        if payload.status != BookingStatus.CANCELLED:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "Members may only cancel their own bookings.",
                code="forbidden",
            )
        booking.is_read_by_trainer = False
    elif current_user.role == UserRole.TRAINER:
        tr = _get_trainer_for_user(db, current_user.id)
        if booking.trainer_id != tr.id:
            raise AppException(status.HTTP_403_FORBIDDEN, "Access denied.", code="forbidden")
        booking.is_read_by_member = False
        booking.is_read_by_trainer = True
    else:
        assert_gym_access(current_user, db, booking.gym_id)
        booking.is_read_by_member = False

    booking.status = payload.status
    if payload.trainer_notes is not None:
        booking.trainer_notes = payload.trainer_notes.strip() or None
    booking.updated_at = datetime.now()
    db.add(booking)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=booking.gym_id,
        entity_type="trainer_booking",
        entity_id=booking.id,
        action="update",
        summary=f"Booking #{booking.id} status changed to {booking.status.value}",
    )
    db.commit()
    db.refresh(booking)
    return _serialize_booking(booking)
