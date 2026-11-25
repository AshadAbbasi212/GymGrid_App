from typing import Annotated

from fastapi import APIRouter, Depends, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.dependencies import require_role, resolve_scoped_gym_id
from app.db.session import get_db
from app.models.enums import UserRole
from app.models.operations import AuditLog
from app.models.user import User
from app.schemas.common import PaginatedResponse
from app.schemas.operations import AuditLogRead
from app.services.pagination import paginate_scalars

router = APIRouter(prefix="/audit-logs", tags=["Audit Logs"])


@router.get("", response_model=PaginatedResponse[AuditLogRead])
def list_audit_logs(
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    entity_type: str | None = Query(default=None),
    action: str | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[AuditLogRead]:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)

    stmt = select(AuditLog).order_by(AuditLog.created_at.desc(), AuditLog.id.desc())
    if scoped_gym_id is not None:
        stmt = stmt.where(AuditLog.gym_id == scoped_gym_id)
    if entity_type and entity_type.strip():
        stmt = stmt.where(AuditLog.entity_type == entity_type.strip())
    if action and action.strip():
        stmt = stmt.where(AuditLog.action == action.strip())
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                AuditLog.actor_username.ilike(term),
                AuditLog.summary.ilike(term),
            )
        )

    logs, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[AuditLogRead.model_validate(entry) for entry in logs],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )
