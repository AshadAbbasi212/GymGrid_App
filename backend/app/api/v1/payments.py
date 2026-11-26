import math
from datetime import date
from decimal import Decimal
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query, status
from fastapi.responses import Response
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    get_current_user,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.db.session import get_db
from app.models.enums import PaymentMethod, PaymentStatus, UserRole
from app.models.membership import Member
from app.models.payment import Payment
from app.models.user import User
from app.schemas.common import PaginatedResponse
from app.schemas.payment import OverdueFeeRead, PaymentCreate, PaymentRead, PaymentUpdate
from app.services.audit_service import record_audit_log
from app.services.membership_service import sync_member_status_for_payment
from app.services.pagination import paginate_scalars
from app.services.receipt_service import generate_payment_receipt_pdf
from app.services.serializers import compute_expiry_info, serialize_payment, today_utc

router = APIRouter(prefix="/payments", tags=["Payments"])


def _load_payment_or_404(db: Session, payment_id: int) -> Payment:
    payment = db.scalar(
        select(Payment)
        .options(
            selectinload(Payment.gym),
            selectinload(Payment.member).selectinload(Member.user),
            selectinload(Payment.member).selectinload(Member.membership_plan),
        )
        .where(Payment.id == payment_id)
    )
    if payment is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Payment not found.", code="payment_not_found"
        )
    return payment


@router.get("/overdue", response_model=PaginatedResponse[OverdueFeeRead])
def list_overdue_fees(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[OverdueFeeRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    today = today_utc()

    stmt = (
        select(Member)
        .join(Member.user)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.payments),
        )
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(Member.gym_id == scoped_gym_id)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                User.first_name.ilike(term),
                User.last_name.ilike(term),
                User.email.ilike(term),
                User.username.ilike(term),
            )
        )

    members = list(db.scalars(stmt).all())
    overdue_items: list[OverdueFeeRead] = []

    for member in members:
        end_date, is_expired, _ = compute_expiry_info(member, reference_date=today)
        latest_payment = (
            max(member.payments, key=lambda p: (p.payment_date, p.id))
            if member.payments
            else None
        )
        unpaid_overdue_payment = next(
            (
                p
                for p in sorted(member.payments, key=lambda x: (x.payment_date, x.id), reverse=True)
                if p.status in (PaymentStatus.PENDING, PaymentStatus.FAILED)
                and p.due_date is not None
                and p.due_date < today
            ),
            None,
        )

        due_date: date | None = None
        if is_expired and end_date is not None:
            due_date = end_date
        elif unpaid_overdue_payment is not None and unpaid_overdue_payment.due_date is not None:
            due_date = unpaid_overdue_payment.due_date

        if due_date is None:
            continue

        days_overdue = max(1, (today - due_date).days)
        amount_due = (
            unpaid_overdue_payment.amount
            if unpaid_overdue_payment is not None
            else (member.membership_plan.price if member.membership_plan else Decimal("0.00"))
        )

        overdue_items.append(
            OverdueFeeRead(
                member_id=member.id,
                gym_id=member.gym_id,
                gym_name=member.gym.name,
                gym_currency=member.gym.currency,
                member_name=member.user.full_name,
                member_email=member.user.email,
                phone=member.user.phone,
                plan_name=member.membership_plan.name if member.membership_plan else None,
                amount_due=amount_due,
                due_date=due_date,
                days_overdue=days_overdue,
                latest_payment_status=latest_payment.status if latest_payment else None,
            )
        )

    overdue_items.sort(key=lambda item: item.days_overdue, reverse=True)
    total = len(overdue_items)
    total_pages = max(1, math.ceil(total / page_size)) if total > 0 else 1
    start = (page - 1) * page_size
    return PaginatedResponse(
        items=overdue_items[start : start + page_size],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.get("", response_model=PaginatedResponse[PaymentRead])
def list_payments(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    member_id: int | None = Query(default=None),
    payment_status: PaymentStatus | None = Query(default=None, alias="status"),
    payment_method: PaymentMethod | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    search: str | None = Query(default=None),
    sort_by: Literal["payment_date", "amount", "created_at"] = Query(default="payment_date"),
    sort_dir: Literal["asc", "desc"] = Query(default="desc"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[PaymentRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)

    stmt = (
        select(Payment)
        .join(Payment.member)
        .join(Member.user)
        .options(
            selectinload(Payment.gym),
            selectinload(Payment.member).selectinload(Member.user),
        )
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(Payment.gym_id == scoped_gym_id)
    if member_id is not None:
        stmt = stmt.where(Payment.member_id == member_id)
    if payment_status is not None:
        stmt = stmt.where(Payment.status == payment_status)
    if payment_method is not None:
        stmt = stmt.where(Payment.payment_method == payment_method)
    if date_from is not None:
        stmt = stmt.where(Payment.payment_date >= date_from)
    if date_to is not None:
        stmt = stmt.where(Payment.payment_date <= date_to)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                User.username.ilike(term),
                User.email.ilike(term),
                User.first_name.ilike(term),
                User.last_name.ilike(term),
                Payment.notes.ilike(term),
            )
        )

    sort_col = {
        "payment_date": Payment.payment_date,
        "amount": Payment.amount,
        "created_at": Payment.created_at,
    }[sort_by]
    stmt = stmt.order_by(
        sort_col.asc() if sort_dir == "asc" else sort_col.desc(),
        Payment.id.desc(),
    )

    payments, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_payment(p) for p in payments],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("", response_model=PaymentRead, status_code=status.HTTP_201_CREATED)
def create_payment(
    payload: PaymentCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> PaymentRead:
    member = db.scalar(
        select(Member).options(selectinload(Member.user)).where(Member.id == payload.member_id)
    )
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")
    assert_gym_access(current_user, db, member.gym_id)

    payment = Payment(
        member_id=member.id,
        gym_id=member.gym_id,
        amount=payload.amount,
        payment_date=payload.payment_date or today_utc(),
        due_date=payload.due_date or member.end_date,
        payment_method=payload.payment_method,
        status=payload.status,
        notes=payload.notes.strip() if payload.notes else None,
    )
    db.add(payment)
    db.flush()
    sync_member_status_for_payment(db, member, payment)
    db.add(member)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="payment",
        entity_id=payment.id,
        action="create",
        summary=(
            f"Recorded {payment.status.value} payment of ${payment.amount:.2f} "
            f"for {member.user.full_name}"
        ),
        changes={
            "member_id": member.id,
            "amount": str(payment.amount),
            "method": payment.payment_method.value,
            "status": payment.status.value,
        },
    )
    db.commit()
    return serialize_payment(_load_payment_or_404(db, payment.id))


@router.get("/{payment_id}", response_model=PaymentRead)
def get_payment(
    payment_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> PaymentRead:
    payment = _load_payment_or_404(db, payment_id)
    assert_gym_access(current_user, db, payment.gym_id)
    return serialize_payment(payment)


@router.patch("/{payment_id}", response_model=PaymentRead)
def update_payment(
    payment_id: int,
    payload: PaymentUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> PaymentRead:
    payment = _load_payment_or_404(db, payment_id)
    assert_gym_access(current_user, db, payment.gym_id)

    changes: dict[str, object] = {}
    if payload.amount is not None:
        changes["amount"] = str(payload.amount)
        payment.amount = payload.amount
    if payload.payment_date is not None:
        changes["payment_date"] = payload.payment_date.isoformat()
        payment.payment_date = payload.payment_date
    if payload.due_date is not None:
        changes["due_date"] = payload.due_date.isoformat()
        payment.due_date = payload.due_date
    if payload.payment_method is not None:
        changes["payment_method"] = payload.payment_method.value
        payment.payment_method = payload.payment_method
    if payload.notes is not None:
        payment.notes = payload.notes.strip() or None
    if payload.status is not None:
        changes["status"] = f"{payment.status.value} -> {payload.status.value}"
        payment.status = payload.status
        sync_member_status_for_payment(db, payment.member, payment)
        db.add(payment.member)

    db.add(payment)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=payment.gym_id,
        entity_type="payment",
        entity_id=payment.id,
        action="update",
        summary=f"Updated payment #{payment.id} ({payment.member.user.full_name})",
        changes=changes or None,
    )
    db.commit()
    return serialize_payment(_load_payment_or_404(db, payment.id))


@router.get("/{payment_id}/receipt")
def download_payment_receipt(
    payment_id: int,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> Response:
    payment = _load_payment_or_404(db, payment_id)
    if current_user.role == UserRole.MEMBER:
        if payment.member.user_id != current_user.id:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "You can only download receipts for your own payments.",
                code="forbidden",
            )
    else:
        assert_gym_access(current_user, db, payment.gym_id)

    pdf_bytes = generate_payment_receipt_pdf(payment)
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="gymgrid-receipt-{payment.id}.pdf"'
        },
    )
