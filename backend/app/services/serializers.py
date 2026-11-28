from datetime import UTC, date, datetime, timedelta
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.coaching import Trainer
from app.models.gym import GymAdmin
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.payment import Payment
from app.models.user import User
from app.schemas.auth import UserRead
from app.schemas.gym import GymAdminRead
from app.schemas.locker import LockerRead
from app.schemas.member import MemberDetailRead, MemberRead
from app.schemas.payment import PaymentRead
from app.schemas.plan import MembershipPlanRead


def today_utc() -> date:
    return datetime.now(UTC).date()


def format_money(amount: Decimal | float | int, currency: str = "USD") -> str:
    code = (currency or "USD").upper()
    if code == "USD":
        return f"${amount:.2f}"
    return f"{code} {amount:.2f}"


def compute_end_date(start_date: date, duration_in_days: int) -> date:
    return start_date + timedelta(days=duration_in_days)


def compute_expiry_info(
    member: Member,
    reference_date: date | None = None,
) -> tuple[date | None, bool, int | None]:
    ref = reference_date or today_utc()
    end_date = member.end_date
    if end_date is None and member.start_date and member.membership_plan:
        end_date = compute_end_date(member.start_date, member.membership_plan.duration_in_days)
    if end_date is None:
        return None, False, None
    days_remaining = (end_date - ref).days
    return end_date, days_remaining < 0, days_remaining


def serialize_user(user: User, db: Session | None = None) -> UserRead:
    gym_id: int | None = None
    member_id: int | None = None
    trainer_id: int | None = None
    if user.gym_admin_profile is not None:
        gym_id = user.gym_admin_profile.gym_id
    elif db is not None:
        gym_id = db.scalar(select(GymAdmin.gym_id).where(GymAdmin.user_id == user.id))

    if user.trainer_profile is not None:
        trainer_id = user.trainer_profile.id
        if gym_id is None:
            gym_id = user.trainer_profile.gym_id
    elif db is not None:
        tr = db.scalar(select(Trainer).where(Trainer.user_id == user.id))
        if tr is not None:
            trainer_id = tr.id
            if gym_id is None:
                gym_id = tr.gym_id

    if user.member_profile is not None:
        member_id = user.member_profile.id
    elif db is not None:
        member_id = db.scalar(select(Member.id).where(Member.user_id == user.id))

    return UserRead(
        id=user.id,
        username=user.username,
        email=user.email,
        first_name=user.first_name,
        last_name=user.last_name,
        full_name=user.full_name,
        role=user.role,
        phone=user.phone,
        address=user.address,
        is_active=user.is_active,
        gym_id=gym_id,
        member_id=member_id,
        trainer_id=trainer_id,
        created_at=user.created_at,
    )


def serialize_gym_admin(admin: GymAdmin) -> GymAdminRead:
    return GymAdminRead(
        id=admin.id,
        user_id=admin.user_id,
        gym_id=admin.gym_id,
        gym_name=admin.gym.name,
        username=admin.user.username,
        email=admin.user.email,
        first_name=admin.user.first_name,
        last_name=admin.user.last_name,
        full_name=admin.user.full_name,
        phone=admin.user.phone,
        is_active=admin.user.is_active,
        created_at=admin.created_at,
    )


def serialize_plan(plan: MembershipPlan) -> MembershipPlanRead:
    return MembershipPlanRead(
        id=plan.id,
        gym_id=plan.gym_id,
        gym_name=plan.gym.name if plan.gym else None,
        gym_currency=plan.gym.currency if plan.gym else "USD",
        name=plan.name,
        price=plan.price,
        duration_in_days=plan.duration_in_days,
        description=plan.description,
        is_active=plan.is_active,
        created_at=plan.created_at,
        updated_at=plan.updated_at,
    )


def serialize_locker(locker: Locker) -> LockerRead:
    assigned_name = None
    if locker.assigned_member and locker.assigned_member.user:
        assigned_name = locker.assigned_member.user.full_name
    return LockerRead(
        id=locker.id,
        gym_id=locker.gym_id,
        gym_name=locker.gym.name if locker.gym else None,
        locker_number=locker.locker_number,
        is_available=locker.is_available,
        assigned_member_id=locker.assigned_member_id,
        assigned_member_name=assigned_name,
        created_at=locker.created_at,
        updated_at=locker.updated_at,
    )


def serialize_payment(payment: Payment) -> PaymentRead:
    member_name = None
    member_email = None
    if payment.member and payment.member.user:
        member_name = payment.member.user.full_name
        member_email = payment.member.user.email
    return PaymentRead(
        id=payment.id,
        member_id=payment.member_id,
        gym_id=payment.gym_id,
        gym_name=payment.gym.name if payment.gym else None,
        gym_currency=payment.gym.currency if payment.gym else "USD",
        member_name=member_name,
        member_email=member_email,
        amount=payment.amount,
        payment_date=payment.payment_date,
        due_date=payment.due_date,
        is_overdue=(
            payment.due_date is not None
            and payment.due_date < today_utc()
            and payment.status.value != "paid"
        ),
        payment_method=payment.payment_method,
        status=payment.status,
        notes=payment.notes,
        created_at=payment.created_at,
        updated_at=payment.updated_at,
    )


def serialize_member(member: Member, db: Session | None = None) -> MemberRead:
    today = today_utc()
    end_date, is_expired, days_remaining = compute_expiry_info(member, reference_date=today)
    latest_payment = None
    if member.payments:
        latest_payment = max(member.payments, key=lambda p: (p.payment_date, p.id))
    elif db is not None:
        latest_payment = db.scalar(
            select(Payment)
            .where(Payment.member_id == member.id)
            .order_by(Payment.payment_date.desc(), Payment.id.desc())
            .limit(1)
        )

    is_overdue = bool(
        is_expired
        or (
            latest_payment is not None
            and latest_payment.status.value in ("pending", "failed")
            and end_date is not None
            and end_date < today
        )
    )

    assigned_trainer_name = None
    assigned_trainer_specialty = None
    if member.assigned_trainer is not None:
        assigned_trainer_specialty = member.assigned_trainer.specialty
        if member.assigned_trainer.user is not None:
            assigned_trainer_name = member.assigned_trainer.user.full_name

    return MemberRead(
        id=member.id,
        user_id=member.user_id,
        gym_id=member.gym_id,
        gym_name=member.gym.name,
        gym_currency=member.gym.currency,
        username=member.user.username,
        email=member.user.email,
        first_name=member.user.first_name,
        last_name=member.user.last_name,
        full_name=member.user.full_name,
        phone=member.user.phone,
        address=member.user.address,
        membership_plan_id=member.membership_plan_id,
        membership_plan_name=member.membership_plan.name if member.membership_plan else None,
        membership_plan_price=str(member.membership_plan.price) if member.membership_plan else None,
        membership_plan_duration_days=(
            member.membership_plan.duration_in_days if member.membership_plan else None
        ),
        start_date=member.start_date,
        end_date=end_date,
        due_date=end_date,
        is_active=member.is_active,
        is_expired=is_expired,
        is_overdue=is_overdue,
        days_remaining=days_remaining,
        latest_payment_status=latest_payment.status if latest_payment else None,
        locker_id=member.locker.id if member.locker else None,
        locker_number=member.locker.locker_number if member.locker else None,
        assigned_trainer_id=member.assigned_trainer_id,
        assigned_trainer_name=assigned_trainer_name,
        assigned_trainer_specialty=assigned_trainer_specialty,
        created_at=member.created_at,
        updated_at=member.updated_at,
    )


def serialize_member_detail(member: Member, db: Session | None = None) -> MemberDetailRead:
    base = serialize_member(member, db=db)
    sorted_payments = sorted(
        member.payments, key=lambda p: (p.payment_date, p.id), reverse=True
    )
    return MemberDetailRead(
        **base.model_dump(),
        plan=serialize_plan(member.membership_plan) if member.membership_plan else None,
        locker=serialize_locker(member.locker) if member.locker else None,
        payments=[serialize_payment(p) for p in sorted_payments],
    )
