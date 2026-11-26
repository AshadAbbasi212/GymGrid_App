from typing import Annotated

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.rate_limit import rate_limit
from app.db.session import get_db
from app.models.gym import Gym, GymRequest
from app.schemas.common import PaginatedResponse
from app.schemas.gym import GymRequestCreate, GymRequestRead, PublicGymWithPlans
from app.services.pagination import paginate_scalars
from app.services.serializers import serialize_plan

router = APIRouter(prefix="/public", tags=["Public"])


@router.get("/gyms", response_model=PaginatedResponse[PublicGymWithPlans])
def list_public_gyms(
    db: Annotated[Session, Depends(get_db)],
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[PublicGymWithPlans]:
    stmt = (
        select(Gym)
        .options(selectinload(Gym.plans))
        .where(Gym.is_active.is_(True))
        .order_by(Gym.name.asc())
    )
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(or_(Gym.name.ilike(term), Gym.address.ilike(term)))

    gyms, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    items = [
        PublicGymWithPlans(
            id=gym.id,
            name=gym.name,
            address=gym.address,
            contact_number=gym.contact_number,
            currency=gym.currency,
            plans=[serialize_plan(plan) for plan in gym.plans if plan.is_active],
        )
        for gym in gyms
    ]
    return PaginatedResponse(
        items=items,
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post(
    "/gym-requests",
    response_model=GymRequestRead,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(rate_limit("public_gym_requests", max_requests=10, window_seconds=60))],
)
def submit_gym_request(
    payload: GymRequestCreate,
    db: Annotated[Session, Depends(get_db)],
) -> GymRequestRead:
    req = GymRequest(
        name=payload.name.strip(),
        email=payload.email.lower().strip(),
        phone=payload.phone.strip(),
        message=payload.message.strip(),
    )
    db.add(req)
    db.commit()
    db.refresh(req)
    return GymRequestRead.model_validate(req)
