"""enable postgres rls and revoke anon grants

Revision ID: e8b3c1f9a204
Revises: d4a8c7e2f109
Create Date: 2026-11-28 11:35:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "e8b3c1f9a204"
down_revision: str | Sequence[str] | None = "d4a8c7e2f109"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    bind = op.get_bind()
    if bind.dialect.name != "postgresql":
        return

    preparer = bind.dialect.identifier_preparer
    tables = [
        row[0]
        for row in bind.execute(
            sa.text("SELECT tablename FROM pg_tables WHERE schemaname = 'public'")
        ).all()
    ]
    for table_name in tables:
        quoted = preparer.quote_identifier(table_name)
        op.execute(sa.text(f"ALTER TABLE public.{quoted} ENABLE ROW LEVEL SECURITY"))

    op.execute(sa.text("REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon, authenticated"))
    op.execute(sa.text("REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon, authenticated"))
    op.execute(sa.text("REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM anon, authenticated"))
    op.execute(
        sa.text(
            "ALTER DEFAULT PRIVILEGES IN SCHEMA public "
            "REVOKE ALL ON TABLES FROM anon, authenticated"
        )
    )
    op.execute(
        sa.text(
            "ALTER DEFAULT PRIVILEGES IN SCHEMA public "
            "REVOKE ALL ON SEQUENCES FROM anon, authenticated"
        )
    )


def downgrade() -> None:
    bind = op.get_bind()
    if bind.dialect.name != "postgresql":
        return

    preparer = bind.dialect.identifier_preparer
    tables = [
        row[0]
        for row in bind.execute(
            sa.text("SELECT tablename FROM pg_tables WHERE schemaname = 'public'")
        ).all()
    ]
    for table_name in tables:
        quoted = preparer.quote_identifier(table_name)
        op.execute(sa.text(f"ALTER TABLE public.{quoted} DISABLE ROW LEVEL SECURITY"))
