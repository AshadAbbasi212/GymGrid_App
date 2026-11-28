from typing import Annotated

from fastapi import APIRouter, Body, Depends, Query, status
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import require_role
from app.core.errors import AppException
from app.db.session import get_db
from app.models.coaching import Trainer, TrainerBooking
from app.models.enums import PaymentStatus, UserRole
from app.models.gym import Gym
from app.models.locker import Locker
from app.models.membership import Member
from app.models.operations import AttendanceRecord
from app.models.payment import Payment
from app.models.user import User
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.locker import LockerRead
from app.schemas.member import (
    MemberChangePlanRequest,
    MemberDetailRead,
    MemberOnboardRequest,
    MemberSelfProfileRead,
)
from app.schemas.operations import (
    AttendanceRead,
    InAppNotificationRead,
    InAppNotificationsResponse,
    NotificationMarkReadRequest,
)
from app.schemas.payment import PaymentRead
from app.services.membership_service import (
    assign_plan_to_member,
    unassign_member_locker,
    validate_plan_belongs_to_gym,
)
from app.services.pagination import paginate_scalars
from app.services.reminder_service import (
    list_in_app_notifications,
    mark_in_app_notifications_read,
)
from app.services.serializers import (
    compute_expiry_info,
    serialize_locker,
    serialize_member_detail,
    serialize_payment,
    serialize_user,
)

router = APIRouter(prefix="/member", tags=["Member Portal"])


def _load_member_for_user(db: Session, user_id: int) -> Member | None:
    return db.scalar(
        select(Member)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.locker),
            selectinload(Member.assigned_trainer).selectinload(Trainer.user),
            selectinload(Member.payments).selectinload(Payment.gym),
        )
        .where(Member.user_id == user_id)
    )


@router.get("/me", response_model=MemberSelfProfileRead)
def get_my_member_profile(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberSelfProfileRead:
    member = _load_member_for_user(db, current_user.id)
    return MemberSelfProfileRead(
        user=serialize_user(current_user, db=db),
        member=serialize_member_detail(member, db=db) if member else None,
    )


@router.post("/me/onboard", response_model=MemberDetailRead, status_code=status.HTTP_201_CREATED)
def onboard_member(
    payload: MemberOnboardRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    existing = _load_member_for_user(db, current_user.id)
    if existing is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "Member profile is already registered. Use change-plan to switch or renew plans.",
            code="already_onboarded",
        )

    gym = db.get(Gym, payload.gym_id)
    if gym is None or not gym.is_active:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
    plan = validate_plan_belongs_to_gym(db, payload.membership_plan_id, gym.id)

    current_user.phone = payload.phone.strip()
    current_user.address = payload.address.strip()
    db.add(current_user)

    member = Member(user_id=current_user.id, gym_id=gym.id, is_active=False)
    db.add(member)
    db.flush()

    assign_plan_to_member(
        db=db,
        member=member,
        plan=plan,
        create_payment=True,
        payment_method=payload.payment_method,
        payment_status=PaymentStatus.PENDING,
        notes=f"Self-registration: {plan.name}",
    )
    db.commit()
    reloaded = _load_member_for_user(db, current_user.id)
    assert reloaded is not None
    return serialize_member_detail(reloaded, db=db)


@router.post("/me/change-plan", response_model=MemberDetailRead)
def change_my_plan(
    payload: MemberChangePlanRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> MemberDetailRead:
    member = _load_member_for_user(db, current_user.id)
    if member is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND,
            "Please complete registration by selecting a gym and plan first.",
            code="member_not_onboarded",
        )

    gym = db.get(Gym, payload.gym_id)
    if gym is None or not gym.is_active:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")
    plan = validate_plan_belongs_to_gym(db, payload.membership_plan_id, gym.id)

    switching_gym = member.gym_id != gym.id
    if switching_gym:
        unassign_member_locker(db, member.id)
        member.assigned_trainer_id = None
        member.gym_id = gym.id
        next_active = False
    else:
        _, is_expired, _ = compute_expiry_info(member)
        next_active = bool(member.is_active and not is_expired)

    assign_plan_to_member(
        db=db,
        member=member,
        plan=plan,
        is_active=next_active,
        create_payment=True,
        payment_method=payload.payment_method,
        payment_status=PaymentStatus.PENDING,
        notes=f"Member plan update: {plan.name}",
    )
    db.commit()
    reloaded = _load_member_for_user(db, current_user.id)
    assert reloaded is not None
    return serialize_member_detail(reloaded, db=db)


@router.get("/me/payments", response_model=PaginatedResponse[PaymentRead])
def get_my_payments(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[PaymentRead]:
    member = db.scalar(select(Member).where(Member.user_id == current_user.id))
    if member is None:
        return PaginatedResponse(items=[], total=0, page=page, page_size=page_size, total_pages=1)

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


@router.get("/me/locker", response_model=LockerRead | None)
def get_my_locker(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> LockerRead | None:
    member = db.scalar(select(Member).where(Member.user_id == current_user.id))
    if member is None:
        return None
    locker = db.scalar(
        select(Locker)
        .options(
            selectinload(Locker.gym),
            selectinload(Locker.assigned_member).selectinload(Member.user),
        )
        .where(Locker.assigned_member_id == member.id)
    )
    return serialize_locker(locker) if locker else None


@router.get("/me/attendance", response_model=PaginatedResponse[AttendanceRead])
def get_my_attendance(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[AttendanceRead]:
    member = db.scalar(
        select(Member)
        .options(selectinload(Member.user), selectinload(Member.membership_plan))
        .where(Member.user_id == current_user.id)
    )
    if member is None:
        return PaginatedResponse(items=[], total=0, page=page, page_size=page_size, total_pages=1)

    stmt = (
        select(AttendanceRecord)
        .where(AttendanceRecord.member_id == member.id)
        .order_by(AttendanceRecord.check_in_at.desc())
    )
    records, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[
            AttendanceRead(
                id=r.id,
                member_id=r.member_id,
                gym_id=r.gym_id,
                member_name=member.user.full_name,
                member_email=member.user.email,
                plan_name=member.membership_plan.name if member.membership_plan else None,
                attendance_date=r.attendance_date,
                check_in_at=r.check_in_at,
                check_out_at=r.check_out_at,
                notes=r.notes,
            )
            for r in records
        ],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.get("/me/notifications", response_model=InAppNotificationsResponse)
def get_my_notifications(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
    limit: int = Query(default=20, ge=1, le=50),
) -> InAppNotificationsResponse:
    member = db.scalar(
        select(Member)
        .options(selectinload(Member.user), selectinload(Member.gym))
        .where(Member.user_id == current_user.id)
    )
    if member is None:
        return InAppNotificationsResponse(unread_count=0, items=[])

    reminder_resp = list_in_app_notifications(
        db, audience="member", member_id=member.id, limit=limit
    )
    booking_rows = list(
        db.scalars(
            select(TrainerBooking)
            .options(selectinload(TrainerBooking.trainer).selectinload(Trainer.user))
            .where(TrainerBooking.member_id == member.id)
            .order_by(TrainerBooking.updated_at.desc())
            .limit(10)
        ).all()
    )
    booking_items = [
        InAppNotificationRead(
            id=-b.id,
            reminder_type="booking_update",
            member_id=member.id,
            member_name=member.user.full_name,
            gym_id=b.gym_id,
            gym_name=member.gym.name if member.gym else "",
            title=f"Trainer Session {b.status.value.title()}",
            message=(
                f"{b.trainer.user.full_name if b.trainer and b.trainer.user else 'Trainer'} · "
                f"{b.session_date.isoformat()} at {b.start_time}"
                + (f" — {b.trainer_notes}" if b.trainer_notes else "")
            ),
            is_read=b.is_read_by_member,
            sent_at=b.updated_at,
            action_href="/member/trainers",
        )
        for b in booking_rows
    ]
    combined = sorted(
        [*reminder_resp.items, *booking_items], key=lambda item: item.sent_at, reverse=True
    )[:limit]
    unread_count = reminder_resp.unread_count + sum(
        1 for b in booking_rows if not b.is_read_by_member
    )
    return InAppNotificationsResponse(unread_count=unread_count, items=combined)


@router.post("/me/notifications/read", response_model=MessageResponse)
def mark_my_notifications_read(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
    payload: Annotated[NotificationMarkReadRequest | None, Body()] = None,
) -> MessageResponse:
    member = db.scalar(select(Member).where(Member.user_id == current_user.id))
    if member is None:
        return MessageResponse(message="No notifications to update.")
    target_id = payload.notification_id if payload else None
    updated = 0
    if target_id is None or target_id > 0:
        updated += mark_in_app_notifications_read(
            db,
            audience="member",
            notification_id=target_id,
            member_id=member.id,
        )
    if target_id is None or target_id < 0:
        b_stmt = select(TrainerBooking).where(
            TrainerBooking.member_id == member.id,
            TrainerBooking.is_read_by_member.is_(False),
        )
        if target_id is not None and target_id < 0:
            b_stmt = b_stmt.where(TrainerBooking.id == abs(target_id))
        bookings = list(db.scalars(b_stmt).all())
        for b in bookings:
            b.is_read_by_member = True
            db.add(b)
            updated += 1
        db.commit()
    return MessageResponse(message=f"Marked {updated} notification(s) as read.")
