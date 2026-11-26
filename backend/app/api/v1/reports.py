import csv
from datetime import date
from decimal import Decimal
from io import StringIO
from typing import Annotated

from fastapi import APIRouter, Depends, Query
from fastapi.responses import Response
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import require_role, resolve_scoped_gym_id
from app.db.session import get_db
from app.models.enums import PaymentStatus, UserRole
from app.models.gym import Gym
from app.models.membership import Member, MembershipPlan
from app.models.operations import AttendanceRecord
from app.models.payment import Payment
from app.models.user import User
from app.schemas.operations import MonthlyReportRead, MonthlyReportRow, PlanBreakdownRow
from app.services.serializers import compute_expiry_info, today_utc

router = APIRouter(prefix="/reports", tags=["Reports & Exports"])


def _month_keys(num_months: int, end_date: date) -> list[str]:
    keys: list[str] = []
    year = end_date.year
    month = end_date.month
    for _ in range(num_months):
        keys.append(f"{year:04d}-{month:02d}")
        month -= 1
        if month == 0:
            month = 12
            year -= 1
    keys.reverse()
    return keys


def _build_monthly_report(db: Session, scoped_gym_id: int | None, months: int) -> MonthlyReportRead:
    today = today_utc()
    keys = _month_keys(months, today)
    key_set = set(keys)

    buckets: dict[str, dict[str, Decimal | int]] = {
        k: {
            "revenue_paid": Decimal("0.00"),
            "pending_amount": Decimal("0.00"),
            "failed_amount": Decimal("0.00"),
            "payments_count": 0,
            "new_members": 0,
            "attendance_check_ins": 0,
        }
        for k in keys
    }

    pay_stmt = select(Payment)
    mem_stmt = select(Member).options(
        selectinload(Member.membership_plan),
        selectinload(Member.user),
        selectinload(Member.gym),
        selectinload(Member.locker),
    )
    att_stmt = select(AttendanceRecord)
    plan_stmt = select(MembershipPlan)

    if scoped_gym_id is not None:
        pay_stmt = pay_stmt.where(Payment.gym_id == scoped_gym_id)
        mem_stmt = mem_stmt.where(Member.gym_id == scoped_gym_id)
        att_stmt = att_stmt.where(AttendanceRecord.gym_id == scoped_gym_id)
        plan_stmt = plan_stmt.where(MembershipPlan.gym_id == scoped_gym_id)

    payments = list(db.scalars(pay_stmt).all())
    members = list(db.scalars(mem_stmt).all())
    attendance = list(db.scalars(att_stmt).all())
    plans = list(db.scalars(plan_stmt).all())

    total_revenue = Decimal("0.00")
    total_pending = Decimal("0.00")

    for p in payments:
        if p.status == PaymentStatus.PAID:
            total_revenue += p.amount
        elif p.status == PaymentStatus.PENDING:
            total_pending += p.amount
        mkey = p.payment_date.strftime("%Y-%m")
        if mkey in key_set:
            b = buckets[mkey]
            b["payments_count"] = int(b["payments_count"]) + 1
            if p.status == PaymentStatus.PAID:
                b["revenue_paid"] = Decimal(b["revenue_paid"]) + p.amount
            elif p.status == PaymentStatus.PENDING:
                b["pending_amount"] = Decimal(b["pending_amount"]) + p.amount
            else:
                b["failed_amount"] = Decimal(b["failed_amount"]) + p.amount

    active_members = 0
    for m in members:
        _, is_expired, _ = compute_expiry_info(m, reference_date=today)
        if m.is_active and not is_expired:
            active_members += 1
        ref_date = m.start_date or m.created_at.date()
        mkey = ref_date.strftime("%Y-%m")
        if mkey in key_set:
            buckets[mkey]["new_members"] = int(buckets[mkey]["new_members"]) + 1

    for a in attendance:
        mkey = a.attendance_date.strftime("%Y-%m")
        if mkey in key_set:
            buckets[mkey]["attendance_check_ins"] = int(buckets[mkey]["attendance_check_ins"]) + 1

    plan_rows: list[PlanBreakdownRow] = []
    for pl in plans:
        plan_members = [m for m in members if m.membership_plan_id == pl.id]
        plan_active = sum(
            1
            for m in plan_members
            if m.is_active and not compute_expiry_info(m, reference_date=today)[1]
        )
        plan_rows.append(
            PlanBreakdownRow(
                plan_id=pl.id,
                plan_name=pl.name,
                member_count=len(plan_members),
                active_count=plan_active,
                price=pl.price,
            )
        )

    month_rows = [
        MonthlyReportRow(
            month=k,
            revenue_paid=Decimal(buckets[k]["revenue_paid"]),
            pending_amount=Decimal(buckets[k]["pending_amount"]),
            failed_amount=Decimal(buckets[k]["failed_amount"]),
            payments_count=int(buckets[k]["payments_count"]),
            new_members=int(buckets[k]["new_members"]),
            attendance_check_ins=int(buckets[k]["attendance_check_ins"]),
        )
        for k in keys
    ]

    currency = "USD"
    if scoped_gym_id is not None:
        currency = db.scalar(select(Gym.currency).where(Gym.id == scoped_gym_id)) or "USD"

    return MonthlyReportRead(
        currency=currency,
        months=month_rows,
        plans=plan_rows,
        total_revenue=total_revenue,
        total_pending=total_pending,
        total_members=len(members),
        active_members=active_members,
    )


@router.get("/monthly", response_model=MonthlyReportRead)
def get_monthly_report(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    months: int = Query(default=6, ge=1, le=24),
) -> MonthlyReportRead:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    return _build_monthly_report(db, scoped_gym_id, months)


@router.get("/export/revenue.csv")
def export_revenue_csv(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    months: int = Query(default=12, ge=1, le=24),
) -> Response:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    report = _build_monthly_report(db, scoped_gym_id, months)

    buf = StringIO()
    writer = csv.writer(buf)
    writer.writerow(
        [
            "Month",
            "Revenue Paid",
            "Pending Amount",
            "Failed Amount",
            "Payments Count",
            "New Members",
            "Attendance Check-Ins",
        ]
    )
    for row in report.months:
        writer.writerow(
            [
                row.month,
                f"{row.revenue_paid:.2f}",
                f"{row.pending_amount:.2f}",
                f"{row.failed_amount:.2f}",
                row.payments_count,
                row.new_members,
                row.attendance_check_ins,
            ]
        )

    return Response(
        content=buf.getvalue(),
        media_type="text/csv",
        headers={"Content-Disposition": 'attachment; filename="gymgrid-revenue-report.csv"'},
    )


@router.get("/export/members.csv")
def export_members_csv(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
) -> Response:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    stmt = (
        select(Member)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.locker),
        )
        .order_by(Member.created_at.desc())
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(Member.gym_id == scoped_gym_id)
    members = list(db.scalars(stmt).all())

    today = today_utc()
    buf = StringIO()
    writer = csv.writer(buf)
    writer.writerow(
        [
            "Member ID",
            "Full Name",
            "Email",
            "Phone",
            "Gym",
            "Plan",
            "Start Date",
            "End Date",
            "Active",
            "Expired",
            "Locker",
        ]
    )
    for m in members:
        end_date, is_expired, _ = compute_expiry_info(m, reference_date=today)
        writer.writerow(
            [
                m.id,
                m.user.full_name,
                m.user.email,
                m.user.phone,
                m.gym.name,
                m.membership_plan.name if m.membership_plan else "",
                m.start_date.isoformat() if m.start_date else "",
                end_date.isoformat() if end_date else "",
                "Yes" if m.is_active else "No",
                "Yes" if is_expired else "No",
                m.locker.locker_number if m.locker else "",
            ]
        )

    return Response(
        content=buf.getvalue(),
        media_type="text/csv",
        headers={"Content-Disposition": 'attachment; filename="gymgrid-members-report.csv"'},
    )
