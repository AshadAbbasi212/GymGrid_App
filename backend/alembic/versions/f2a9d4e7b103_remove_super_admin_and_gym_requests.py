"""remove super_admin users and gym_requests table

Revision ID: f2a9d4e7b103
Revises: e8b3c1f9a204
Create Date: 2026-11-28 13:20:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "f2a9d4e7b103"
down_revision: str | Sequence[str] | None = "e8b3c1f9a204"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.execute(
        sa.text(
            "UPDATE audit_logs SET actor_user_id = NULL "
            "WHERE actor_user_id IN (SELECT id FROM users WHERE role = 'super_admin')"
        )
    )
    op.execute(sa.text("DELETE FROM users WHERE role = 'super_admin'"))

    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if "gym_requests" in inspector.get_table_names():
        indexes = {idx["name"] for idx in inspector.get_indexes("gym_requests")}
        if op.f("ix_gym_requests_status") in indexes:
            with op.batch_alter_table("gym_requests", schema=None) as batch_op:
                batch_op.drop_index(batch_op.f("ix_gym_requests_status"))
        op.drop_table("gym_requests")


def downgrade() -> None:
    op.create_table(
        "gym_requests",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("name", sa.String(length=100), nullable=False),
        sa.Column("email", sa.String(length=254), nullable=False),
        sa.Column("phone", sa.String(length=20), nullable=False),
        sa.Column("message", sa.Text(), nullable=False),
        sa.Column(
            "status",
            sa.Enum(
                "pending",
                "approved",
                "rejected",
                name="requeststatus",
                native_enum=False,
            ),
            nullable=False,
        ),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_gym_requests")),
    )
    with op.batch_alter_table("gym_requests", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_gym_requests_status"), ["status"], unique=False)
