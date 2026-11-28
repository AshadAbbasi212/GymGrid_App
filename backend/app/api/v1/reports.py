import csv
from datetime import date
from decimal import Decimal
from io import StringIO
from typing import Annotated

from fastapi import APIRouter, Depends, Query, status
from fastapi.responses import Response
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.db.session import get_db
from app.models.commerce import GymExpense, StoreOrder
from app.models.enums import ExpenseCategory, PaymentStatus, StoreOrderStatus, UserRole
from app.models.gym import Gym
from app.models.membership import Member, MembershipPlan
from app.models.operations import AttendanceRecord
from app.models.payment import Payment
from app.models.user import User
from app.schemas.commerce import GymExpenseCreate, GymExpenseRead, GymExpenseUpdate
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.operations import MonthlyReportRead, MonthlyReportRow, PlanBreakdownRow
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars
from app.services.serializers import compute_expiry_info, today_utc

router = APIRouter(prefix="/reports", tags=["Reports & Exports"])


def _csv_safe_cell(value: object) -> str:
    """Neutralize spreadsheet formula injection characters while keeping valid negatives intact."""
    text = "" if value is None else str(value)
    stripped = text.lstrip(" ")
    if not stripped:
        return text
    if stripped[0] in ("=", "@", "\t", "\r"):
        return "'" + text
    if stripped[0] in ("+", "-"):
        try:
            Decimal(stripped)
            if stripped.startswith("+"):
                return "'" + text
            return text
        except Exception:
            return "'" + text
    return text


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


def _serialize_expense(expense: GymExpense) -> GymExpenseRead:
    return GymExpenseRead(
        id=expense.id,
        gym_id=expense.gym_id,
        recorded_by_user_id=expense.recorded_by_user_id,
        recorded_by_name=expense.recorded_by.full_name if expense.recorded_by else None,
        gym_currency=expense.gym.currency if expense.gym else "USD",
        title=expense.title,
        category=expense.category,
        amount=expense.amount,
        expense_date=expense.expense_date,
        notes=expense.notes,
        created_at=expense.created_at,
        updated_at=expense.updated_at,
    )


def _load_expense_or_404(db: Session, expense_id: int) -> GymExpense:
    expense = db.scalar(
        select(GymExpense)
        .options(selectinload(GymExpense.gym), selectinload(GymExpense.recorded_by))
        .where(GymExpense.id == expense_id)
    )
    if expense is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Expense record not found.", code="expense_not_found"
        )
    return expense


def _build_monthly_report(db: Session, scoped_gym_id: int | None, months: int) -> MonthlyReportRead:
    today = today_utc()
    keys = _month_keys(months, today)
    key_set = set(keys)

    buckets: dict[str, dict[str, Decimal | int]] = {
        k: {
            "membership_revenue": Decimal("0.00"),
            "store_revenue": Decimal("0.00"),
            "pending_amount": Decimal("0.00"),
            "failed_amount": Decimal("0.00"),
            "expenses_total": Decimal("0.00"),
            "payments_count": 0,
            "store_orders_count": 0,
            "new_members": 0,
            "attendance_check_ins": 0,
        }
        for k in keys
    }

    pay_stmt = select(Payment)
    order_stmt = select(StoreOrder)
    exp_stmt = select(GymExpense)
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
        order_stmt = order_stmt.where(StoreOrder.gym_id == scoped_gym_id)
        exp_stmt = exp_stmt.where(GymExpense.gym_id == scoped_gym_id)
        mem_stmt = mem_stmt.where(Member.gym_id == scoped_gym_id)
        att_stmt = att_stmt.where(AttendanceRecord.gym_id == scoped_gym_id)
        plan_stmt = plan_stmt.where(MembershipPlan.gym_id == scoped_gym_id)

    payments = list(db.scalars(pay_stmt).all())
    orders = list(db.scalars(order_stmt).all())
    expenses = list(db.scalars(exp_stmt).all())
    members = list(db.scalars(mem_stmt).all())
    attendance = list(db.scalars(att_stmt).all())
    plans = list(db.scalars(plan_stmt).all())

    membership_revenue = Decimal("0.00")
    store_revenue = Decimal("0.00")
    total_pending = Decimal("0.00")
    total_expenses = Decimal("0.00")

    for p in payments:
        if p.status == PaymentStatus.PAID:
            membership_revenue += p.amount
        elif p.status == PaymentStatus.PENDING:
            total_pending += p.amount
        mkey = p.payment_date.strftime("%Y-%m")
        if mkey in key_set:
            b = buckets[mkey]
            b["payments_count"] = int(b["payments_count"]) + 1
            if p.status == PaymentStatus.PAID:
                b["membership_revenue"] = Decimal(b["membership_revenue"]) + p.amount
            elif p.status == PaymentStatus.PENDING:
                b["pending_amount"] = Decimal(b["pending_amount"]) + p.amount
            else:
                b["failed_amount"] = Decimal(b["failed_amount"]) + p.amount

    for o in orders:
        if o.status == StoreOrderStatus.PAID:
            store_revenue += o.total_amount
        elif o.status == StoreOrderStatus.PENDING:
            total_pending += o.total_amount
        mkey = o.purchased_at.strftime("%Y-%m")
        if mkey in key_set:
            b = buckets[mkey]
            b["store_orders_count"] = int(b["store_orders_count"]) + 1
            if o.status == StoreOrderStatus.PAID:
                b["store_revenue"] = Decimal(b["store_revenue"]) + o.total_amount
            elif o.status == StoreOrderStatus.PENDING:
                b["pending_amount"] = Decimal(b["pending_amount"]) + o.total_amount

    for e in expenses:
        total_expenses += e.amount
        mkey = e.expense_date.strftime("%Y-%m")
        if mkey in key_set:
            buckets[mkey]["expenses_total"] = Decimal(buckets[mkey]["expenses_total"]) + e.amount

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

    month_rows: list[MonthlyReportRow] = []
    for k in keys:
        m_rev = Decimal(buckets[k]["membership_revenue"])
        s_rev = Decimal(buckets[k]["store_revenue"])
        rev_paid = m_rev + s_rev
        exp_tot = Decimal(buckets[k]["expenses_total"])
        month_rows.append(
            MonthlyReportRow(
                month=k,
                revenue_paid=rev_paid,
                membership_revenue=m_rev,
                store_revenue=s_rev,
                pending_amount=Decimal(buckets[k]["pending_amount"]),
                failed_amount=Decimal(buckets[k]["failed_amount"]),
                expenses_total=exp_tot,
                net_profit=rev_paid - exp_tot,
                payments_count=int(buckets[k]["payments_count"]),
                store_orders_count=int(buckets[k]["store_orders_count"]),
                new_members=int(buckets[k]["new_members"]),
                attendance_check_ins=int(buckets[k]["attendance_check_ins"]),
            )
        )

    currency = "USD"
    if scoped_gym_id is not None:
        currency = db.scalar(select(Gym.currency).where(Gym.id == scoped_gym_id)) or "USD"

    total_revenue = membership_revenue + store_revenue
    return MonthlyReportRead(
        currency=currency,
        months=month_rows,
        plans=plan_rows,
        total_revenue=total_revenue,
        membership_revenue=membership_revenue,
        store_revenue=store_revenue,
        total_pending=total_pending,
        total_expenses=total_expenses,
        net_profit=total_revenue - total_expenses,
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


@router.get("/expenses", response_model=PaginatedResponse[GymExpenseRead])
def list_gym_expenses(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    category: ExpenseCategory | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[GymExpenseRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    stmt = select(GymExpense).options(
        selectinload(GymExpense.gym), selectinload(GymExpense.recorded_by)
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(GymExpense.gym_id == scoped_gym_id)
    if category is not None:
        stmt = stmt.where(GymExpense.category == category)
    if date_from is not None:
        stmt = stmt.where(GymExpense.expense_date >= date_from)
    if date_to is not None:
        stmt = stmt.where(GymExpense.expense_date <= date_to)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(or_(GymExpense.title.ilike(term), GymExpense.notes.ilike(term)))

    stmt = stmt.order_by(GymExpense.expense_date.desc(), GymExpense.id.desc())
    items, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_expense(e) for e in items],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/expenses", response_model=GymExpenseRead, status_code=status.HTTP_201_CREATED)
def create_gym_expense(
    payload: GymExpenseCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
) -> GymExpenseRead:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    if scoped_gym_id is None:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "A gym must be specified when recording an expense.",
            code="gym_id_required",
        )

    expense = GymExpense(
        gym_id=scoped_gym_id,
        recorded_by_user_id=current_user.id,
        title=payload.title.strip(),
        category=payload.category,
        amount=payload.amount,
        expense_date=payload.expense_date or today_utc(),
        notes=payload.notes.strip() if payload.notes else None,
    )
    db.add(expense)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=scoped_gym_id,
        entity_type="expense",
        entity_id=expense.id,
        action="create",
        summary=(
            f"Recorded expense '{expense.title}' "
            f"({expense.category.value}, {expense.amount:.2f})"
        ),
        changes={
            "title": expense.title,
            "category": expense.category.value,
            "amount": str(expense.amount),
            "expense_date": expense.expense_date.isoformat(),
        },
    )
    db.commit()
    return _serialize_expense(_load_expense_or_404(db, expense.id))


@router.patch("/expenses/{expense_id}", response_model=GymExpenseRead)
def update_gym_expense(
    expense_id: int,
    payload: GymExpenseUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> GymExpenseRead:
    expense = _load_expense_or_404(db, expense_id)
    assert_gym_access(current_user, db, expense.gym_id)

    changes: dict[str, object] = {}
    if payload.title is not None:
        expense.title = payload.title.strip()
        changes["title"] = expense.title
    if payload.category is not None:
        expense.category = payload.category
        changes["category"] = expense.category.value
    if payload.amount is not None:
        expense.amount = payload.amount
        changes["amount"] = str(expense.amount)
    if payload.expense_date is not None:
        expense.expense_date = payload.expense_date
        changes["expense_date"] = expense.expense_date.isoformat()
    if payload.notes is not None:
        expense.notes = payload.notes.strip() or None

    db.add(expense)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=expense.gym_id,
        entity_type="expense",
        entity_id=expense.id,
        action="update",
        summary=f"Updated expense '{expense.title}'",
        changes=changes or None,
    )
    db.commit()
    return _serialize_expense(_load_expense_or_404(db, expense.id))


@router.delete("/expenses/{expense_id}", response_model=MessageResponse)
def delete_gym_expense(
    expense_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    expense = _load_expense_or_404(db, expense_id)
    assert_gym_access(current_user, db, expense.gym_id)
    title = expense.title
    gym_id = expense.gym_id
    db.delete(expense)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym_id,
        entity_type="expense",
        entity_id=expense_id,
        action="delete",
        summary=f"Deleted expense '{title}'",
    )
    db.commit()
    return MessageResponse(message="Expense deleted.")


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
            "Currency",
            "Total Revenue Paid",
            "Membership Revenue",
            "Store & Supplements Revenue",
            "Pending Amount",
            "Failed Amount",
            "Expenses",
            "Net Profit",
            "Payments Count",
            "Store Orders Count",
            "New Members",
            "Attendance Check-Ins",
        ]
    )
    for row in report.months:
        writer.writerow(
            [
                row.month,
                report.currency,
                f"{row.revenue_paid:.2f}",
                f"{row.membership_revenue:.2f}",
                f"{row.store_revenue:.2f}",
                f"{row.pending_amount:.2f}",
                f"{row.failed_amount:.2f}",
                f"{row.expenses_total:.2f}",
                f"{row.net_profit:.2f}",
                row.payments_count,
                row.store_orders_count,
                row.new_members,
                row.attendance_check_ins,
            ]
        )

    return Response(
        content=buf.getvalue(),
        media_type="text/csv",
        headers={"Content-Disposition": 'attachment; filename="gymgrid-revenue-report.csv"'},
    )


@router.get("/export/expenses.csv")
def export_expenses_csv(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
) -> Response:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    stmt = (
        select(GymExpense)
        .options(selectinload(GymExpense.gym), selectinload(GymExpense.recorded_by))
        .order_by(GymExpense.expense_date.desc(), GymExpense.id.desc())
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(GymExpense.gym_id == scoped_gym_id)
    expenses = list(db.scalars(stmt).all())

    buf = StringIO()
    writer = csv.writer(buf)
    writer.writerow(
        ["Expense ID", "Date", "Title", "Category", "Currency", "Amount", "Recorded By", "Notes"]
    )
    for e in expenses:
        writer.writerow(
            [
                e.id,
                e.expense_date.isoformat(),
                _csv_safe_cell(e.title),
                e.category.value,
                _csv_safe_cell(e.gym.currency if e.gym else "USD"),
                f"{e.amount:.2f}",
                _csv_safe_cell(e.recorded_by.full_name if e.recorded_by else ""),
                _csv_safe_cell(e.notes or ""),
            ]
        )

    return Response(
        content=buf.getvalue(),
        media_type="text/csv",
        headers={"Content-Disposition": 'attachment; filename="gymgrid-expenses-report.csv"'},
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
                _csv_safe_cell(m.user.full_name),
                _csv_safe_cell(m.user.email),
                _csv_safe_cell(m.user.phone),
                _csv_safe_cell(m.gym.name),
                _csv_safe_cell(m.membership_plan.name if m.membership_plan else ""),
                m.start_date.isoformat() if m.start_date else "",
                end_date.isoformat() if end_date else "",
                "Yes" if m.is_active else "No",
                "Yes" if is_expired else "No",
                _csv_safe_cell(m.locker.locker_number if m.locker else ""),
            ]
        )

    return Response(
        content=buf.getvalue(),
        media_type="text/csv",
        headers={"Content-Disposition": 'attachment; filename="gymgrid-members-report.csv"'},
    )
