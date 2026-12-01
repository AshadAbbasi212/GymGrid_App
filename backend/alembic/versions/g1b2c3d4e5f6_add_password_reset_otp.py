"""add password reset otp columns to users

Revision ID: g1b2c3d4e5f6
Revises: f2a9d4e7b103
Create Date: 2026-12-01 12:08:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "g1b2c3d4e5f6"
down_revision: str | Sequence[str] | None = "f2a9d4e7b103"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column("users", sa.Column("reset_otp_hash", sa.String(length=255), nullable=True))
    op.add_column(
        "users",
        sa.Column("reset_otp_expires_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "users",
        sa.Column("reset_otp_attempts", sa.Integer(), nullable=False, server_default="0"),
    )


def downgrade() -> None:
    op.drop_column("users", "reset_otp_attempts")
    op.drop_column("users", "reset_otp_expires_at")
    op.drop_column("users", "reset_otp_hash")
