"""add gym currency

Revision ID: 4c8f1a2d9e10
Revises: 991ac597238d
Create Date: 2026-11-26 12:05:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "4c8f1a2d9e10"
down_revision: str | Sequence[str] | None = "991ac597238d"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    with op.batch_alter_table("gyms", schema=None) as batch_op:
        batch_op.add_column(
            sa.Column("currency", sa.String(length=10), server_default="USD", nullable=False)
        )


def downgrade() -> None:
    with op.batch_alter_table("gyms", schema=None) as batch_op:
        batch_op.drop_column("currency")
