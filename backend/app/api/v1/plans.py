from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    get_current_user,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.db.session import get_db
from app.models.coaching import Trainer
from app.models.enums import UserRole
from app.models.gym import Gym
from app.models.membership import Member, MembershipPlan
from app.models.user import User
from app.schemas.common import MessageResponse, PaginatedResponse
from app.schemas.plan import MembershipPlanCreate, MembershipPlanRead, MembershipPlanUpdate
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars
from app.services.serializers import serialize_plan

router = APIRouter(prefix="/plans", tags=["Membership Plans"])


@router.get("", response_model=PaginatedResponse[MembershipPlanRead])
def list_plans(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    is_active: bool | None = Query(default=None),
    search: str | None = Query(default=None),
    sort_by: Literal["name", "price", "duration_in_days", "created_at"] = Query(
        default="created_at"
    ),
    sort_dir: Literal["asc", "desc"] = Query(default="desc"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[MembershipPlanRead]:
    stmt = select(MembershipPlan).options(selectinload(MembershipPlan.gym))

    if current_user.role == UserRole.GYM_ADMIN:
        scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
        stmt = stmt.where(MembershipPlan.gym_id == scoped_gym_id)
        if is_active is not None:
            stmt = stmt.where(MembershipPlan.is_active.is_(is_active))
    else:
        user_gym_id: int | None = None
        if current_user.role == UserRole.MEMBER:
            user_gym_id = db.scalar(
                select(Member.gym_id).where(Member.user_id == current_user.id)
            )
        elif current_user.role == UserRole.TRAINER:
            user_gym_id = db.scalar(
                select(Trainer.gym_id).where(Trainer.user_id == current_user.id)
            )
        if user_gym_id is None:
            return PaginatedResponse(
                items=[], total=0, page=page, page_size=page_size, total_pages=1
            )
        if gym_id is not None and gym_id != user_gym_id:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "Access denied for another gym's plans.",
                code="cross_gym_forbidden",
            )
        stmt = stmt.join(MembershipPlan.gym).where(
            MembershipPlan.gym_id == user_gym_id,
            MembershipPlan.is_active.is_(True),
            Gym.is_active.is_(True),
        )

    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(MembershipPlan.name.ilike(term), MembershipPlan.description.ilike(term))
        )

    sort_col = {
        "name": MembershipPlan.name,
        "price": MembershipPlan.price,
        "duration_in_days": MembershipPlan.duration_in_days,
        "created_at": MembershipPlan.created_at,
    }[sort_by]
    stmt = stmt.order_by(sort_col.asc() if sort_dir == "asc" else sort_col.desc())

    plans, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[serialize_plan(p) for p in plans],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("", response_model=MembershipPlanRead, status_code=status.HTTP_201_CREATED)
def create_plan(
    payload: MembershipPlanCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MembershipPlanRead:
    target_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=payload.gym_id)
    if db.get(Gym, target_gym_id) is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Gym not found.", code="gym_not_found")

    plan = MembershipPlan(
        gym_id=target_gym_id,
        name=payload.name.strip(),
        price=payload.price,
        duration_in_days=payload.duration_in_days,
        description=payload.description.strip() if payload.description else None,
        is_active=payload.is_active,
    )
    db.add(plan)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=target_gym_id,
        entity_type="plan",
        entity_id=plan.id,
        action="create",
        summary=f"Created plan '{plan.name}' (${plan.price:.2f}, {plan.duration_in_days}d)",
    )
    db.commit()
    db.refresh(plan)
    return serialize_plan(plan)


@router.get("/{plan_id}", response_model=MembershipPlanRead)
def get_plan(
    plan_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MembershipPlanRead:
    plan = db.scalar(
        select(MembershipPlan)
        .options(selectinload(MembershipPlan.gym))
        .where(MembershipPlan.id == plan_id)
    )
    if plan is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Plan not found.", code="plan_not_found")
    assert_gym_access(current_user, db, plan.gym_id)
    return serialize_plan(plan)


@router.patch("/{plan_id}", response_model=MembershipPlanRead)
def update_plan(
    plan_id: int,
    payload: MembershipPlanUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MembershipPlanRead:
    plan = db.scalar(
        select(MembershipPlan)
        .options(selectinload(MembershipPlan.gym))
        .where(MembershipPlan.id == plan_id)
    )
    if plan is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Plan not found.", code="plan_not_found")
    assert_gym_access(current_user, db, plan.gym_id)

    if payload.name is not None:
        plan.name = payload.name.strip()
    if payload.price is not None:
        plan.price = payload.price
    if payload.duration_in_days is not None:
        plan.duration_in_days = payload.duration_in_days
    if payload.description is not None:
        plan.description = payload.description.strip() or None
    if payload.is_active is not None:
        plan.is_active = payload.is_active

    db.add(plan)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=plan.gym_id,
        entity_type="plan",
        entity_id=plan.id,
        action="update",
        summary=f"Updated plan '{plan.name}'",
        changes=payload.model_dump(exclude_none=True),
    )
    db.commit()
    db.refresh(plan)
    return serialize_plan(plan)


@router.delete("/{plan_id}", response_model=MessageResponse)
def delete_plan(
    plan_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    plan = db.get(MembershipPlan, plan_id)
    if plan is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Plan not found.", code="plan_not_found")
    assert_gym_access(current_user, db, plan.gym_id)

    member_count = int(
        db.scalar(select(func.count(Member.id)).where(Member.membership_plan_id == plan.id)) or 0
    )
    if member_count > 0:
        raise AppException(
            status.HTTP_409_CONFLICT,
            "Cannot delete a membership plan that is currently assigned to members.",
            code="plan_in_use",
        )

    record_audit_log(
        db,
        actor=current_user,
        gym_id=plan.gym_id,
        entity_type="plan",
        entity_id=plan.id,
        action="delete",
        summary=f"Deleted plan '{plan.name}'",
    )
    db.delete(plan)
    db.commit()
    return MessageResponse(message="Membership plan deleted successfully.")
