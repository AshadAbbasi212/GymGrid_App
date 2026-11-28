from datetime import UTC, date, datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
)
from sqlalchemy import Enum as SAEnum
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import BookingStatus, ExperienceLevel, FitnessGoal

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.membership import Member
    from app.models.user import User


def utcnow() -> datetime:
    return datetime.now(UTC)


def today_utc() -> date:
    return datetime.now(UTC).date()


class Trainer(Base):
    __tablename__ = "trainers"
    __table_args__ = (
        CheckConstraint("hourly_rate >= 0", name="non_negative_trainer_rate"),
        CheckConstraint("experience_years >= 0", name="non_negative_trainer_exp"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False
    )
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    specialty: Mapped[str] = mapped_column(
        String(120), default="Strength & Conditioning", nullable=False
    )
    bio: Mapped[str | None] = mapped_column(Text, nullable=True)
    hourly_rate: Mapped[Decimal] = mapped_column(
        Numeric(10, 2), default=Decimal("0.00"), nullable=False
    )
    experience_years: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    is_available_for_booking: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow, nullable=False
    )

    user: Mapped["User"] = relationship(back_populates="trainer_profile")
    gym: Mapped["Gym"] = relationship()
    availabilities: Mapped[list["TrainerAvailability"]] = relationship(
        back_populates="trainer", cascade="all, delete-orphan"
    )
    bookings: Mapped[list["TrainerBooking"]] = relationship(
        back_populates="trainer", cascade="all, delete-orphan"
    )
    assigned_members: Mapped[list["Member"]] = relationship(back_populates="assigned_trainer")


class TrainerAvailability(Base):
    __tablename__ = "trainer_availabilities"
    __table_args__ = (
        CheckConstraint("day_of_week >= 0 AND day_of_week <= 6", name="valid_day_of_week"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    trainer_id: Mapped[int] = mapped_column(
        ForeignKey("trainers.id", ondelete="CASCADE"), index=True, nullable=False
    )
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    day_of_week: Mapped[int] = mapped_column(Integer, nullable=False, index=True)
    start_time: Mapped[str] = mapped_column(String(5), nullable=False)
    end_time: Mapped[str] = mapped_column(String(5), nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )

    trainer: Mapped["Trainer"] = relationship(back_populates="availabilities")
    gym: Mapped["Gym"] = relationship()


class TrainerBooking(Base):
    __tablename__ = "trainer_bookings"
    __table_args__ = (
        CheckConstraint("duration_minutes > 0", name="positive_booking_duration"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    trainer_id: Mapped[int] = mapped_column(
        ForeignKey("trainers.id", ondelete="CASCADE"), index=True, nullable=False
    )
    member_id: Mapped[int] = mapped_column(
        ForeignKey("members.id", ondelete="CASCADE"), index=True, nullable=False
    )
    session_date: Mapped[date] = mapped_column(Date, nullable=False, index=True)
    start_time: Mapped[str] = mapped_column(String(5), nullable=False)
    duration_minutes: Mapped[int] = mapped_column(Integer, default=60, nullable=False)
    status: Mapped[BookingStatus] = mapped_column(
        SAEnum(BookingStatus, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=BookingStatus.PENDING,
        nullable=False,
        index=True,
    )
    goal_notes: Mapped[str | None] = mapped_column(String(255), nullable=True)
    trainer_notes: Mapped[str | None] = mapped_column(String(500), nullable=True)
    is_read_by_trainer: Mapped[bool] = mapped_column(
        Boolean, default=False, server_default="0", nullable=False
    )
    is_read_by_member: Mapped[bool] = mapped_column(
        Boolean, default=True, server_default="1", nullable=False
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow, nullable=False
    )

    gym: Mapped["Gym"] = relationship()
    trainer: Mapped["Trainer"] = relationship(back_populates="bookings")
    member: Mapped["Member"] = relationship()


class MemberBodyProfile(Base):
    __tablename__ = "member_body_profiles"
    __table_args__ = (
        CheckConstraint("weight_kg > 0", name="positive_weight_kg"),
        CheckConstraint("height_cm > 0", name="positive_height_cm"),
        CheckConstraint(
            "workout_days_per_week >= 1 AND workout_days_per_week <= 7", name="valid_days_wk"
        ),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    member_id: Mapped[int] = mapped_column(
        ForeignKey("members.id", ondelete="CASCADE"), unique=True, nullable=False
    )
    weight_kg: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    height_cm: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    age: Mapped[int | None] = mapped_column(Integer, nullable=True)
    fitness_goal: Mapped[FitnessGoal] = mapped_column(
        SAEnum(FitnessGoal, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=FitnessGoal.GENERAL_FITNESS,
        nullable=False,
    )
    experience_level: Mapped[ExperienceLevel] = mapped_column(
        SAEnum(ExperienceLevel, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=ExperienceLevel.BEGINNER,
        nullable=False,
    )
    workout_days_per_week: Mapped[int] = mapped_column(Integer, default=4, nullable=False)
    injuries_or_notes: Mapped[str | None] = mapped_column(String(300), nullable=True)
    bmi: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    bmi_category: Mapped[str] = mapped_column(String(40), nullable=False)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow, nullable=False
    )

    member: Mapped["Member"] = relationship()


class WorkoutLog(Base):
    __tablename__ = "workout_logs"
    __table_args__ = (
        CheckConstraint("duration_minutes > 0", name="positive_workout_duration"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    member_id: Mapped[int] = mapped_column(
        ForeignKey("members.id", ondelete="CASCADE"), index=True, nullable=False
    )
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    workout_date: Mapped[date] = mapped_column(Date, default=today_utc, nullable=False, index=True)
    workout_type: Mapped[str] = mapped_column(String(80), nullable=False)
    muscle_groups: Mapped[str] = mapped_column(String(200), default="", nullable=False)
    exercises_summary: Mapped[str] = mapped_column(Text, default="", nullable=False)
    duration_minutes: Mapped[int] = mapped_column(Integer, default=45, nullable=False)
    calories_burned: Mapped[int | None] = mapped_column(Integer, nullable=True)
    notes: Mapped[str | None] = mapped_column(String(300), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )

    member: Mapped["Member"] = relationship()
    gym: Mapped["Gym"] = relationship()
