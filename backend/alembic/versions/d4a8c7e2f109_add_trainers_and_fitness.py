"""add trainers, bookings, body profiles, and workout logs

Revision ID: d4a8c7e2f109
Revises: 9c2f4e1a8b30
Create Date: 2026-11-26 19:00:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "d4a8c7e2f109"
down_revision: str | Sequence[str] | None = "9c2f4e1a8b30"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "trainers",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("specialty", sa.String(length=120), nullable=False),
        sa.Column("bio", sa.Text(), nullable=True),
        sa.Column("hourly_rate", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column("experience_years", sa.Integer(), nullable=False),
        sa.Column("is_available_for_booking", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("hourly_rate >= 0", name=op.f("ck_trainers_non_negative_trainer_rate")),
        sa.CheckConstraint("experience_years >= 0", name=op.f("ck_trainers_non_negative_trainer_exp")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_trainers_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], name=op.f("fk_trainers_user_id_users"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_trainers")),
        sa.UniqueConstraint("user_id", name=op.f("uq_trainers_user_id")),
    )
    with op.batch_alter_table("trainers", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_trainers_gym_id"), ["gym_id"], unique=False)

    with op.batch_alter_table("members", schema=None) as batch_op:
        batch_op.add_column(sa.Column("assigned_trainer_id", sa.Integer(), nullable=True))
        batch_op.create_index(batch_op.f("ix_members_assigned_trainer_id"), ["assigned_trainer_id"], unique=False)
        batch_op.create_foreign_key(
            batch_op.f("fk_members_assigned_trainer_id_trainers"),
            "trainers",
            ["assigned_trainer_id"],
            ["id"],
            ondelete="SET NULL",
        )

    op.create_table(
        "trainer_availabilities",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("trainer_id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("day_of_week", sa.Integer(), nullable=False),
        sa.Column("start_time", sa.String(length=5), nullable=False),
        sa.Column("end_time", sa.String(length=5), nullable=False),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("day_of_week >= 0 AND day_of_week <= 6", name=op.f("ck_trainer_availabilities_valid_day_of_week")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_trainer_availabilities_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["trainer_id"], ["trainers.id"], name=op.f("fk_trainer_availabilities_trainer_id_trainers"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_trainer_availabilities")),
    )
    with op.batch_alter_table("trainer_availabilities", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_trainer_availabilities_trainer_id"), ["trainer_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_trainer_availabilities_gym_id"), ["gym_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_trainer_availabilities_day_of_week"), ["day_of_week"], unique=False)

    op.create_table(
        "trainer_bookings",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("trainer_id", sa.Integer(), nullable=False),
        sa.Column("member_id", sa.Integer(), nullable=False),
        sa.Column("session_date", sa.Date(), nullable=False),
        sa.Column("start_time", sa.String(length=5), nullable=False),
        sa.Column("duration_minutes", sa.Integer(), nullable=False),
        sa.Column(
            "status",
            sa.Enum("pending", "confirmed", "completed", "cancelled", name="bookingstatus", native_enum=False),
            nullable=False,
        ),
        sa.Column("goal_notes", sa.String(length=255), nullable=True),
        sa.Column("trainer_notes", sa.String(length=500), nullable=True),
        sa.Column("is_read_by_trainer", sa.Boolean(), server_default=sa.false(), nullable=False),
        sa.Column("is_read_by_member", sa.Boolean(), server_default=sa.true(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("duration_minutes > 0", name=op.f("ck_trainer_bookings_positive_booking_duration")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_trainer_bookings_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["member_id"], ["members.id"], name=op.f("fk_trainer_bookings_member_id_members"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["trainer_id"], ["trainers.id"], name=op.f("fk_trainer_bookings_trainer_id_trainers"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_trainer_bookings")),
    )
    with op.batch_alter_table("trainer_bookings", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_trainer_bookings_gym_id"), ["gym_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_trainer_bookings_trainer_id"), ["trainer_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_trainer_bookings_member_id"), ["member_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_trainer_bookings_session_date"), ["session_date"], unique=False)
        batch_op.create_index(batch_op.f("ix_trainer_bookings_status"), ["status"], unique=False)

    op.create_table(
        "member_body_profiles",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("member_id", sa.Integer(), nullable=False),
        sa.Column("weight_kg", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("height_cm", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("age", sa.Integer(), nullable=True),
        sa.Column(
            "fitness_goal",
            sa.Enum(
                "fat_loss",
                "muscle_gain",
                "strength",
                "endurance",
                "general_fitness",
                name="fitnessgoal",
                native_enum=False,
            ),
            nullable=False,
        ),
        sa.Column(
            "experience_level",
            sa.Enum("beginner", "intermediate", "advanced", name="experiencelevel", native_enum=False),
            nullable=False,
        ),
        sa.Column("workout_days_per_week", sa.Integer(), nullable=False),
        sa.Column("injuries_or_notes", sa.String(length=300), nullable=True),
        sa.Column("bmi", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("bmi_category", sa.String(length=40), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("weight_kg > 0", name=op.f("ck_member_body_profiles_positive_weight_kg")),
        sa.CheckConstraint("height_cm > 0", name=op.f("ck_member_body_profiles_positive_height_cm")),
        sa.CheckConstraint("workout_days_per_week >= 1 AND workout_days_per_week <= 7", name=op.f("ck_member_body_profiles_valid_days_wk")),
        sa.ForeignKeyConstraint(["member_id"], ["members.id"], name=op.f("fk_member_body_profiles_member_id_members"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_member_body_profiles")),
        sa.UniqueConstraint("member_id", name=op.f("uq_member_body_profiles_member_id")),
    )

    op.create_table(
        "workout_logs",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("member_id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("workout_date", sa.Date(), nullable=False),
        sa.Column("workout_type", sa.String(length=80), nullable=False),
        sa.Column("muscle_groups", sa.String(length=200), nullable=False),
        sa.Column("exercises_summary", sa.Text(), nullable=False),
        sa.Column("duration_minutes", sa.Integer(), nullable=False),
        sa.Column("calories_burned", sa.Integer(), nullable=True),
        sa.Column("notes", sa.String(length=300), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("duration_minutes > 0", name=op.f("ck_workout_logs_positive_workout_duration")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_workout_logs_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["member_id"], ["members.id"], name=op.f("fk_workout_logs_member_id_members"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_logs")),
    )
    with op.batch_alter_table("workout_logs", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_workout_logs_member_id"), ["member_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_workout_logs_gym_id"), ["gym_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_workout_logs_workout_date"), ["workout_date"], unique=False)


def downgrade() -> None:
    op.drop_table("workout_logs")
    op.drop_table("member_body_profiles")
    op.drop_table("trainer_bookings")
    op.drop_table("trainer_availabilities")
    with op.batch_alter_table("members", schema=None) as batch_op:
        batch_op.drop_constraint(batch_op.f("fk_members_assigned_trainer_id_trainers"), type_="foreignkey")
        batch_op.drop_index(batch_op.f("ix_members_assigned_trainer_id"))
        batch_op.drop_column("assigned_trainer_id")
    op.drop_table("trainers")
