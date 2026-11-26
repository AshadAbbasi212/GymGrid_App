from typing import Annotated

from fastapi import APIRouter, Body, Depends, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import require_role, resolve_scoped_gym_id
from app.db.session import get_db
from app.models.enums import ReminderType, UserRole
from app.models.membership import Member
from app.models.operations import ReminderLog
from app.models.user import User
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.operations import (
    InAppNotificationsResponse,
    NotificationMarkReadRequest,
    ReminderLogRead,
    ReminderRunSummary,
)
from app.services.pagination import paginate_scalars
from app.services.reminder_service import (
    list_in_app_notifications,
    mark_in_app_notifications_read,
    run_due_and_renewal_reminders,
)

router = APIRouter(prefix="/reminders", tags=["Reminders"])


@router.get("", response_model=PaginatedResponse[ReminderLogRead])
def list_reminders(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    reminder_type: ReminderType | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[ReminderLogRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    stmt = (
        select(ReminderLog)
        .join(ReminderLog.member)
        .join(Member.user)
        .options(selectinload(ReminderLog.member).selectinload(Member.user))
        .order_by(ReminderLog.sent_at.desc())
    )
    if scoped_gym_id is not None:
        stmt = stmt.where(ReminderLog.gym_id == scoped_gym_id)
    if reminder_type is not None:
        stmt = stmt.where(ReminderLog.reminder_type == reminder_type)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                ReminderLog.recipient_email.ilike(term),
                ReminderLog.subject.ilike(term),
                User.first_name.ilike(term),
                User.last_name.ilike(term),
            )
        )

    logs, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[
            ReminderLogRead(
                id=log.id,
                member_id=log.member_id,
                gym_id=log.gym_id,
                member_name=log.member.user.full_name,
                reminder_type=log.reminder_type,
                recipient_email=log.recipient_email,
                subject=log.subject,
                message=log.message,
                is_read_by_member=log.is_read_by_member,
                is_read_by_admin=log.is_read_by_admin,
                sent_at=log.sent_at,
            )
            for log in logs
        ],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/run", response_model=ReminderRunSummary)
def trigger_reminders_now(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
) -> ReminderRunSummary:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    return run_due_and_renewal_reminders(db, gym_id=scoped_gym_id)


@router.get("/notifications", response_model=InAppNotificationsResponse)
def get_admin_notifications(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=50),
) -> InAppNotificationsResponse:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    return list_in_app_notifications(db, audience="admin", gym_id=scoped_gym_id, limit=limit)


@router.post("/notifications/read", response_model=MessageResponse)
def mark_admin_notifications_read(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    payload: Annotated[NotificationMarkReadRequest | None, Body()] = None,
    gym_id: int | None = Query(default=None),
) -> MessageResponse:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    updated = mark_in_app_notifications_read(
        db,
        audience="admin",
        notification_id=payload.notification_id if payload else None,
        gym_id=scoped_gym_id,
    )
    return MessageResponse(message=f"Marked {updated} notification(s) as read.")
