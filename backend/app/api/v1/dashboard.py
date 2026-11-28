from datetime import UTC, datetime, timedelta
from decimal import Decimal
from typing import Annotated

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import require_role, resolve_scoped_gym_id
from app.db.session import get_db
from app.models.commerce import StoreOrder
from app.models.enums import PaymentStatus, RequestStatus, StoreOrderStatus, UserRole
from app.models.gym import Gym, GymAdmin, GymRequest
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.payment import Payment
from app.models.user import User
from app.schemas.dashboard import DashboardStatsRead
from app.services.serializers import compute_expiry_info, today_utc

router = APIRouter(prefix="/dashboard", tags=["Dashboard"])


@router.get("/stats", response_model=DashboardStatsRead)
def get_dashboard_stats(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
) -> DashboardStatsRead:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    today = today_utc()
    soon_cutoff = today + timedelta(days=7)
    month_start = today.replace(day=1)

    member_stmt = select(Member).options(
        selectinload(Member.membership_plan),
        selectinload(Member.payments),
    )
    if scoped_gym_id is not None:
        member_stmt = member_stmt.where(Member.gym_id == scoped_gym_id)
    members = list(db.scalars(member_stmt).all())

    active_members = 0
    inactive_members = 0
    pending_activation_count = 0
    expiring_soon = 0
    expired_members = 0
    unpaid_or_overdue_count = 0

    for member in members:
        end_date, is_expired, _ = compute_expiry_info(member, reference_date=today)
        if member.is_active and not is_expired:
            active_members += 1
        else:
            inactive_members += 1

        if not member.is_active and any(
            p.status == PaymentStatus.PENDING for p in member.payments
        ):
            pending_activation_count += 1

        if is_expired:
            expired_members += 1
        elif end_date is not None and today <= end_date <= soon_cutoff:
            expiring_soon += 1

        latest_payment = (
            max(member.payments, key=lambda p: (p.payment_date, p.id))
            if member.payments
            else None
        )
        has_unpaid_fee = (
            latest_payment is not None
            and latest_payment.status in (PaymentStatus.PENDING, PaymentStatus.FAILED)
        )
        if has_unpaid_fee or is_expired:
            unpaid_or_overdue_count += 1

    month_start_dt = datetime(month_start.year, month_start.month, 1, tzinfo=UTC)
    rev_stmt = select(func.coalesce(func.sum(Payment.amount), 0)).where(
        Payment.status == PaymentStatus.PAID,
        Payment.payment_date >= month_start,
    )
    store_rev_stmt = select(func.coalesce(func.sum(StoreOrder.total_amount), 0)).where(
        StoreOrder.status == StoreOrderStatus.PAID,
        StoreOrder.purchased_at >= month_start_dt,
    )
    pending_stmt = select(
        func.count(Payment.id), func.coalesce(func.sum(Payment.amount), 0)
    ).where(Payment.status == PaymentStatus.PENDING)
    locker_stmt = select(Locker)
    plan_stmt = select(func.count(MembershipPlan.id))

    if scoped_gym_id is not None:
        rev_stmt = rev_stmt.where(Payment.gym_id == scoped_gym_id)
        store_rev_stmt = store_rev_stmt.where(StoreOrder.gym_id == scoped_gym_id)
        pending_stmt = pending_stmt.where(Payment.gym_id == scoped_gym_id)
        locker_stmt = locker_stmt.where(Locker.gym_id == scoped_gym_id)
        plan_stmt = plan_stmt.where(MembershipPlan.gym_id == scoped_gym_id)

    revenue_this_month = Decimal(db.scalar(rev_stmt) or 0) + Decimal(
        db.scalar(store_rev_stmt) or 0
    )
    pending_row = db.execute(pending_stmt).one()
    pending_payments_count = int(pending_row[0] or 0)
    pending_payments_amount = Decimal(pending_row[1] or 0)

    lockers = list(db.scalars(locker_stmt).all())
    total_lockers = len(lockers)
    available_lockers = sum(1 for locker in lockers if locker.is_available)
    occupied_lockers = total_lockers - available_lockers
    total_plans = int(db.scalar(plan_stmt) or 0)

    total_gyms = None
    total_gym_admins = None
    pending_gym_requests = None
    if current_user.role == UserRole.SUPER_ADMIN:
        total_gyms = int(db.scalar(select(func.count(Gym.id))) or 0)
        total_gym_admins = int(db.scalar(select(func.count(GymAdmin.id))) or 0)
        pending_gym_requests = int(
            db.scalar(
                select(func.count(GymRequest.id)).where(
                    GymRequest.status == RequestStatus.PENDING
                )
            )
            or 0
        )

    currency = "USD"
    if scoped_gym_id is not None:
        currency = db.scalar(select(Gym.currency).where(Gym.id == scoped_gym_id)) or "USD"

    return DashboardStatsRead(
        total_members=len(members),
        active_members=active_members,
        inactive_members=inactive_members,
        pending_activation_count=pending_activation_count,
        expiring_soon=expiring_soon,
        expired_members=expired_members,
        currency=currency,
        revenue_this_month=revenue_this_month,
        pending_payments_count=pending_payments_count,
        pending_payments_amount=pending_payments_amount,
        unpaid_or_overdue_count=unpaid_or_overdue_count,
        total_lockers=total_lockers,
        available_lockers=available_lockers,
        occupied_lockers=occupied_lockers,
        total_plans=total_plans,
        total_gyms=total_gyms,
        total_gym_admins=total_gym_admins,
        pending_gym_requests=pending_gym_requests,
    )
