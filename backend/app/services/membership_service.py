from datetime import date

from fastapi import status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import AppException
from app.models.enums import PaymentMethod, PaymentStatus
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.payment import Payment
from app.services.serializers import compute_end_date, today_utc


def validate_plan_belongs_to_gym(
    db: Session,
    plan_id: int,
    gym_id: int,
) -> MembershipPlan:
    plan = db.get(MembershipPlan, plan_id)
    if plan is None:
        raise AppException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Membership plan not found.",
            code="plan_not_found",
        )
    if plan.gym_id != gym_id:
        raise AppException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Membership plan does not belong to the selected gym.",
            code="plan_gym_mismatch",
        )
    return plan


def unassign_member_locker(db: Session, member_id: int) -> Locker | None:
    locker = db.scalar(select(Locker).where(Locker.assigned_member_id == member_id))
    if locker is not None:
        locker.assigned_member_id = None
        locker.is_available = True
        db.add(locker)
    return locker


def assign_plan_to_member(
    db: Session,
    member: Member,
    plan: MembershipPlan,
    start_date: date | None = None,
    end_date: date | None = None,
    is_active: bool | None = None,
    create_payment: bool = True,
    payment_method: PaymentMethod = PaymentMethod.CASH,
    payment_status: PaymentStatus = PaymentStatus.PENDING,
    notes: str | None = None,
) -> Payment | None:
    if plan.gym_id != member.gym_id:
        raise AppException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Membership plan does not belong to this member's gym.",
            code="plan_gym_mismatch",
        )

    effective_start = start_date or today_utc()
    effective_end = end_date or compute_end_date(effective_start, plan.duration_in_days)
    if effective_end < effective_start:
        raise AppException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="End date cannot be earlier than start date.",
            code="invalid_date_range",
        )

    member.membership_plan_id = plan.id
    member.start_date = effective_start
    member.end_date = effective_end
    if is_active is not None:
        member.is_active = is_active
    elif create_payment:
        member.is_active = payment_status == PaymentStatus.PAID
    db.add(member)

    payment: Payment | None = None
    if create_payment:
        payment = Payment(
            member_id=member.id,
            gym_id=member.gym_id,
            amount=plan.price,
            payment_date=today_utc(),
            due_date=effective_end,
            payment_method=payment_method,
            status=payment_status,
            notes=notes or f"Plan assignment: {plan.name}",
        )
        db.add(payment)

    return payment


def sync_member_status_for_payment(
    db: Session,
    member: Member,
    payment: Payment,
) -> None:
    """Sync member active state only when updating or recording the latest billing record."""
    latest_id = db.scalar(
        select(Payment.id)
        .where(Payment.member_id == member.id)
        .order_by(Payment.payment_date.desc(), Payment.id.desc())
        .limit(1)
    )
    if latest_id is not None and latest_id != payment.id:
        return

    if payment.status == PaymentStatus.PAID:
        member.is_active = True
    elif payment.status == PaymentStatus.FAILED:
        member.is_active = False
