from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from app.core.security import validate_password_strength
from app.models.enums import BookingStatus, ExperienceLevel, FitnessGoal


class TrainerAvailabilityCreate(BaseModel):
    day_of_week: int = Field(ge=0, le=6)
    start_time: str = Field(pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    end_time: str = Field(pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    is_active: bool = True


class TrainerAvailabilityRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    trainer_id: int
    gym_id: int
    day_of_week: int
    start_time: str
    end_time: str
    is_active: bool


class TrainerCreate(BaseModel):
    gym_id: int | None = None
    username: str = Field(min_length=3, max_length=150, pattern=r"^[a-zA-Z0-9_.-]+$")
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    first_name: str = Field(min_length=1, max_length=150)
    last_name: str = Field(min_length=1, max_length=150)
    phone: str = Field(default="", max_length=20)
    specialty: str = Field(default="Strength & Conditioning", min_length=2, max_length=120)
    bio: str | None = Field(default=None, max_length=1000)
    hourly_rate: Decimal = Field(default=Decimal("0.00"), ge=0, le=99999)
    experience_years: int = Field(default=1, ge=0, le=70)
    is_available_for_booking: bool = True
    seed_default_availability: bool = True

    @field_validator("password")
    @classmethod
    def check_password_strength(cls, v: str) -> str:
        return validate_password_strength(v)


class TrainerUpdate(BaseModel):
    first_name: str | None = Field(default=None, min_length=1, max_length=150)
    last_name: str | None = Field(default=None, min_length=1, max_length=150)
    phone: str | None = Field(default=None, max_length=20)
    specialty: str | None = Field(default=None, min_length=2, max_length=120)
    bio: str | None = Field(default=None, max_length=1000)
    hourly_rate: Decimal | None = Field(default=None, ge=0, le=99999)
    experience_years: int | None = Field(default=None, ge=0, le=70)
    is_available_for_booking: bool | None = None
    is_active: bool | None = None


class TrainerRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    gym_id: int
    gym_name: str
    gym_currency: str = "USD"
    username: str
    email: str
    first_name: str
    last_name: str
    full_name: str
    phone: str
    specialty: str
    bio: str | None = None
    hourly_rate: Decimal
    experience_years: int
    is_available_for_booking: bool
    is_active: bool
    assigned_members_count: int = 0
    availabilities: list[TrainerAvailabilityRead] = Field(default_factory=list)
    created_at: datetime


class TrainerBookingCreate(BaseModel):
    trainer_id: int
    member_id: int | None = None
    session_date: date
    start_time: str = Field(pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    duration_minutes: int = Field(default=60, ge=15, le=240)
    goal_notes: str | None = Field(default=None, max_length=255)


class TrainerBookingUpdate(BaseModel):
    status: BookingStatus
    trainer_notes: str | None = Field(default=None, max_length=500)


class TrainerBookingRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    trainer_id: int
    trainer_name: str
    trainer_specialty: str
    member_id: int
    member_name: str
    member_email: str
    session_date: date
    start_time: str
    duration_minutes: int
    status: BookingStatus
    goal_notes: str | None = None
    trainer_notes: str | None = None
    created_at: datetime
    updated_at: datetime


class MemberAssignTrainerRequest(BaseModel):
    trainer_id: int | None = None


class BodyProfileUpsert(BaseModel):
    weight_kg: Decimal = Field(gt=15, lt=500)
    height_cm: Decimal = Field(gt=80, lt=300)
    age: int | None = Field(default=None, ge=10, le=120)
    fitness_goal: FitnessGoal = FitnessGoal.GENERAL_FITNESS
    experience_level: ExperienceLevel = ExperienceLevel.BEGINNER
    workout_days_per_week: int = Field(default=4, ge=1, le=7)
    injuries_or_notes: str | None = Field(default=None, max_length=300)


class BodyProfileRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    member_id: int
    weight_kg: Decimal
    height_cm: Decimal
    age: int | None = None
    fitness_goal: FitnessGoal
    experience_level: ExperienceLevel
    workout_days_per_week: int
    injuries_or_notes: str | None = None
    bmi: Decimal
    bmi_category: str
    updated_at: datetime


class WorkoutLogCreate(BaseModel):
    workout_date: date | None = None
    workout_type: str = Field(min_length=2, max_length=80)
    muscle_groups: str = Field(default="", max_length=200)
    exercises_summary: str = Field(default="", max_length=2000)
    duration_minutes: int = Field(default=45, ge=5, le=360)
    calories_burned: int | None = Field(default=None, ge=0, le=5000)
    notes: str | None = Field(default=None, max_length=300)


class WorkoutLogRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    member_id: int
    gym_id: int
    workout_date: date
    workout_type: str
    muscle_groups: str
    exercises_summary: str
    duration_minutes: int
    calories_burned: int | None = None
    notes: str | None = None
    created_at: datetime


class WorkoutSplitRecommendation(BaseModel):
    title: str
    workout_type: str
    muscle_groups: str
    exercises_summary: str
    duration_minutes: int
    estimated_calories: int
    rationale: str


class FitnessRecommendationResponse(BaseModel):
    generated_by: str
    summary: str
    bmi: Decimal | None = None
    bmi_category: str | None = None
    daily_calorie_target: int
    protein_target_g: int
    todays_focus: WorkoutSplitRecommendation
    weekly_plan: list[WorkoutSplitRecommendation]


class FitnessStatsRead(BaseModel):
    workouts_this_week: int
    total_workouts: int
    current_streak_days: int
    last_workout_type: str | None = None
    muscle_counts: dict[str, int] = Field(default_factory=dict)


class FitnessDashboardResponse(BaseModel):
    profile: BodyProfileRead | None = None
    stats: FitnessStatsRead


class TrainerMemberProgressRead(BaseModel):
    member_id: int
    member_name: str
    member_email: str
    plan_name: str | None = None
    body_profile: BodyProfileRead | None = None
    recent_workouts: list[WorkoutLogRead] = Field(default_factory=list)
    stats: FitnessStatsRead


class TrainerPortalRead(BaseModel):
    trainer: TrainerRead
    assigned_members_count: int
    pending_bookings_count: int
    confirmed_bookings_count: int
