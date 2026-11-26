from datetime import UTC, date, datetime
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
from app.db.session import get_db
from app.models.enums import UserRole
from app.models.membership import Member
from app.models.operations import AttendanceRecord
from app.models.user import User
from app.schemas.common import PaginatedResponse
from app.schemas.operations import (
    AttendanceCheckInRequest,
    AttendanceCheckOutRequest,
    AttendanceRead,
    AttendanceSummaryRead,
)
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars
from app.services.reminder_service import (
    ensure_reminder_logged_if_needed,
    get_member_checkin_warnings,
)
from app.services.serializers import compute_expiry_info, today_utc

router = APIRouter(prefix="/attendance", tags=["Attendance"])


def _serialize_attendance(
    rec: AttendanceRecord,
    warnings: list[str] | None = None,
) -> AttendanceRead:
    return AttendanceRead(
        id=rec.id,
        member_id=rec.member_id,
        gym_id=rec.gym_id,
        member_name=rec.member.user.full_name,
        member_email=rec.member.user.email,
        plan_name=rec.member.membership_plan.name if rec.member.membership_plan else None,
        attendance_date=rec.attendance_date,
        check_in_at=rec.check_in_at,
        check_out_at=rec.check_out_at,
        notes=rec.notes,
        warnings=warnings or [],
    )


def _load_attendance_or_404(db: Session, record_id: int) -> AttendanceRecord:
    rec = db.scalar(
        select(AttendanceRecord)
        .options(
            selectinload(AttendanceRecord.member).selectinload(Member.user),
            selectinload(AttendanceRecord.member).selectinload(Member.membership_plan),
        )
        .where(AttendanceRecord.id == record_id)
    )
    if rec is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND,
            "Attendance record not found.",
            code="attendance_not_found",
        )
    return rec


@router.get("/summary", response_model=AttendanceSummaryRead)
def get_attendance_summary(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    attendance_date: date | None = Query(default=None),
) -> AttendanceSummaryRead:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    target_date = attendance_date or today_utc()

    base_stmt = select(func.count(AttendanceRecord.id)).where(
        AttendanceRecord.attendance_date == target_date
    )
    if scoped_gym_id is not None:
        base_stmt = base_stmt.where(AttendanceRecord.gym_id == scoped_gym_id)

    total_visits = int(db.scalar(base_stmt) or 0)
    checked_in = int(
        db.scalar(base_stmt.where(AttendanceRecord.check_out_at.is_(None))) or 0
    )
    completed = int(
        db.scalar(base_stmt.where(AttendanceRecord.check_out_at.is_not(None))) or 0
    )
    return AttendanceSummaryRead(
        attendance_date=target_date,
        total_visits=total_visits,
        currently_checked_in=checked_in,
        completed_sessions=completed,
    )


@router.get("", response_model=PaginatedResponse[AttendanceRead])
def list_attendance(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    attendance_date: date | None = Query(default=None),
    attendance_status: Literal["checked_in", "checked_out"] | None = Query(
        default=None, alias="status"
    ),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[AttendanceRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    target_date = attendance_date or today_utc()

    stmt = (
        select(AttendanceRecord)
        .join(AttendanceRecord.member)
        .join(Member.user)
        .options(
            selectinload(AttendanceRecord.member).selectinload(Member.user),
            selectinload(AttendanceRecord.member).selectinload(Member.membership_plan),
        )
        .where(AttendanceRecord.attendance_date == target_date)
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(AttendanceRecord.gym_id == scoped_gym_id)
    if attendance_status == "checked_in":
        stmt = stmt.where(AttendanceRecord.check_out_at.is_(None))
    elif attendance_status == "checked_out":
        stmt = stmt.where(AttendanceRecord.check_out_at.is_not(None))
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

    stmt = stmt.order_by(AttendanceRecord.check_in_at.desc())
    records, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_attendance(r) for r in records],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/check-in", response_model=AttendanceRead, status_code=status.HTTP_201_CREATED)
def check_in_member(
    payload: AttendanceCheckInRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> AttendanceRead:
    member = db.scalar(
        select(Member)
        .options(
            selectinload(Member.membership_plan),
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.payments),
        )
        .where(Member.id == payload.member_id)
    )
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")
    assert_gym_access(current_user, db, member.gym_id)

    _, is_expired, _ = compute_expiry_info(member)
    if not member.is_active or is_expired:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "Cannot check in an inactive or expired member.",
            code="membership_inactive_or_expired",
        )

    today = today_utc()
    open_record = db.scalar(
        select(AttendanceRecord).where(
            AttendanceRecord.member_id == member.id,
            AttendanceRecord.attendance_date == today,
            AttendanceRecord.check_out_at.is_(None),
        )
    )
    if open_record is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "Member is already checked in today.",
            code="already_checked_in",
        )

    warnings = get_member_checkin_warnings(db, member, reference_date=today)
    if warnings:
        ensure_reminder_logged_if_needed(db, member, reference_date=today)

    record = AttendanceRecord(
        member_id=member.id,
        gym_id=member.gym_id,
        attendance_date=today,
        check_in_at=datetime.now(UTC),
        notes=payload.notes.strip() if payload.notes else None,
    )
    db.add(record)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=member.gym_id,
        entity_type="attendance",
        entity_id=record.id,
        action="check_in",
        summary=f"Checked in {member.user.full_name}",
    )
    db.commit()
    return _serialize_attendance(_load_attendance_or_404(db, record.id), warnings=warnings)


@router.post("/check-out", response_model=AttendanceRead)
def check_out_by_member(
    payload: AttendanceCheckOutRequest,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> AttendanceRead:
    if payload.member_id is None:
        raise AppException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            "member_id is required.",
            code="member_id_required",
        )
    member = db.get(Member, payload.member_id)
    if member is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Member not found.", code="member_not_found")
    assert_gym_access(current_user, db, member.gym_id)

    record = db.scalar(
        select(AttendanceRecord)
        .where(
            AttendanceRecord.member_id == member.id,
            AttendanceRecord.check_out_at.is_(None),
        )
        .order_by(AttendanceRecord.check_in_at.desc())
        .limit(1)
    )
    if record is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND,
            "No open check-in found for this member.",
            code="no_open_checkin",
        )

    record.check_out_at = datetime.now(UTC)
    if payload.notes:
        record.notes = payload.notes.strip()
    db.add(record)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=record.gym_id,
        entity_type="attendance",
        entity_id=record.id,
        action="check_out",
        summary=f"Checked out member #{member.id}",
    )
    db.commit()
    return _serialize_attendance(_load_attendance_or_404(db, record.id))


@router.post("/{record_id}/check-out", response_model=AttendanceRead)
def check_out_record(
    record_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> AttendanceRead:
    record = _load_attendance_or_404(db, record_id)
    assert_gym_access(current_user, db, record.gym_id)
    if record.check_out_at is not None:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "Attendance record is already checked out.",
            code="already_checked_out",
        )

    record.check_out_at = datetime.now(UTC)
    db.add(record)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=record.gym_id,
        entity_type="attendance",
        entity_id=record.id,
        action="check_out",
        summary=f"Checked out {record.member.user.full_name}",
    )
    db.commit()
    return _serialize_attendance(_load_attendance_or_404(db, record.id))
