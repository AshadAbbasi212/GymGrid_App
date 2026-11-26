"""add reminder read flags

Revision ID: 7b3e9d4c1f20
Revises: 4c8f1a2d9e10
Create Date: 2026-11-26 13:55:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "7b3e9d4c1f20"
down_revision: str | Sequence[str] | None = "4c8f1a2d9e10"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    with op.batch_alter_table("reminder_logs", schema=None) as batch_op:
        batch_op.add_column(
            sa.Column(
                "is_read_by_member",
                sa.Boolean(),
                server_default=sa.false(),
                nullable=False,
            )
        )
        batch_op.add_column(
            sa.Column(
                "is_read_by_admin",
                sa.Boolean(),
                server_default=sa.false(),
                nullable=False,
            )
        )


def downgrade() -> None:
    with op.batch_alter_table("reminder_logs", schema=None) as batch_op:
        batch_op.drop_column("is_read_by_admin")
        batch_op.drop_column("is_read_by_member")
