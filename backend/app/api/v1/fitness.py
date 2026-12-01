from typing import Annotated

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.core.errors import AppException
from app.db.session import get_db
from app.models.coaching import MemberBodyProfile, WorkoutLog
from app.models.enums import UserRole
from app.models.membership import Member
from app.models.user import User
from app.schemas.coaching import (
    BodyProfileRead,
    BodyProfileUpsert,
    FitnessDashboardResponse,
    FitnessRecommendationResponse,
    WorkoutLogCreate,
    WorkoutLogRead,
)
from app.schemas.common import MessageResponse, PaginatedResponse
from app.services.ai_fitness_service import (
    build_exercise_recommendations,
    compute_bmi,
    compute_fitness_stats,
)
from app.services.pagination import paginate_scalars
from app.services.serializers import today_utc

router = APIRouter(prefix="/fitness", tags=["Fitness, AI Coach & Workout Logs"])


def _get_member_or_404(db: Session, user_id: int) -> Member:
    member = db.scalar(select(Member).where(Member.user_id == user_id))
    if member is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND,
            "Member profile not found. Ask your gym admin to add you to a gym.",
            code="member_not_found",
        )
    return member


@router.get("/profile", response_model=FitnessDashboardResponse)
def get_fitness_profile(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> FitnessDashboardResponse:
    member = _get_member_or_404(db, current_user.id)
    profile = db.scalar(select(MemberBodyProfile).where(MemberBodyProfile.member_id == member.id))
    logs = list(
        db.scalars(
            select(WorkoutLog)
            .where(WorkoutLog.member_id == member.id)
            .order_by(WorkoutLog.workout_date.desc(), WorkoutLog.id.desc())
        ).all()
    )
    return FitnessDashboardResponse(
        profile=BodyProfileRead.model_validate(profile) if profile else None,
        stats=compute_fitness_stats(logs),
    )


@router.put("/profile", response_model=BodyProfileRead)
def upsert_fitness_profile(
    payload: BodyProfileUpsert,
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> BodyProfileRead:
    member = _get_member_or_404(db, current_user.id)
    bmi, bmi_category = compute_bmi(payload.weight_kg, payload.height_cm)

    profile = db.scalar(select(MemberBodyProfile).where(MemberBodyProfile.member_id == member.id))
    if profile is None:
        profile = MemberBodyProfile(
            member_id=member.id,
            weight_kg=payload.weight_kg,
            height_cm=payload.height_cm,
            age=payload.age,
            fitness_goal=payload.fitness_goal,
            experience_level=payload.experience_level,
            workout_days_per_week=payload.workout_days_per_week,
            injuries_or_notes=(
                payload.injuries_or_notes.strip() if payload.injuries_or_notes else None
            ),
            bmi=bmi,
            bmi_category=bmi_category,
        )
    else:
        profile.weight_kg = payload.weight_kg
        profile.height_cm = payload.height_cm
        profile.age = payload.age
        profile.fitness_goal = payload.fitness_goal
        profile.experience_level = payload.experience_level
        profile.workout_days_per_week = payload.workout_days_per_week
        profile.injuries_or_notes = (
            payload.injuries_or_notes.strip() if payload.injuries_or_notes else None
        )
        profile.bmi = bmi
        profile.bmi_category = bmi_category

    db.add(profile)
    db.commit()
    db.refresh(profile)
    return BodyProfileRead.model_validate(profile)


@router.get("/recommendations", response_model=FitnessRecommendationResponse)
def get_ai_recommendations(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> FitnessRecommendationResponse:
    member = _get_member_or_404(db, current_user.id)
    profile = db.scalar(select(MemberBodyProfile).where(MemberBodyProfile.member_id == member.id))
    recent_logs = list(
        db.scalars(
            select(WorkoutLog)
            .where(WorkoutLog.member_id == member.id)
            .order_by(WorkoutLog.workout_date.desc(), WorkoutLog.id.desc())
            .limit(10)
        ).all()
    )
    return build_exercise_recommendations(profile, recent_logs)


@router.get("/workouts", response_model=PaginatedResponse[WorkoutLogRead])
def list_my_workouts(
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[WorkoutLogRead]:
    member = _get_member_or_404(db, current_user.id)
    stmt = select(WorkoutLog).where(WorkoutLog.member_id == member.id)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            WorkoutLog.workout_type.ilike(term)
            | WorkoutLog.muscle_groups.ilike(term)
            | WorkoutLog.exercises_summary.ilike(term)
        )
    stmt = stmt.order_by(WorkoutLog.workout_date.desc(), WorkoutLog.id.desc())
    items, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[WorkoutLogRead.model_validate(w) for w in items],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/workouts", response_model=WorkoutLogRead, status_code=status.HTTP_201_CREATED)
def log_daily_workout(
    payload: WorkoutLogCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> WorkoutLogRead:
    member = _get_member_or_404(db, current_user.id)
    entry = WorkoutLog(
        member_id=member.id,
        gym_id=member.gym_id,
        workout_date=payload.workout_date or today_utc(),
        workout_type=payload.workout_type.strip(),
        muscle_groups=payload.muscle_groups.strip(),
        exercises_summary=payload.exercises_summary.strip(),
        duration_minutes=payload.duration_minutes,
        calories_burned=payload.calories_burned,
        notes=payload.notes.strip() if payload.notes else None,
    )
    db.add(entry)
    db.commit()
    db.refresh(entry)
    return WorkoutLogRead.model_validate(entry)


@router.delete("/workouts/{log_id}", response_model=MessageResponse)
def delete_workout_log(
    log_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.MEMBER))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    member = _get_member_or_404(db, current_user.id)
    entry = db.get(WorkoutLog, log_id)
    if entry is None or entry.member_id != member.id:
        raise AppException(status.HTTP_404_NOT_FOUND, "Workout log not found.", code="not_found")
    db.delete(entry)
    db.commit()
    return MessageResponse(message="Workout log removed.")
