"""add gym expenses and store tables

Revision ID: 9c2f4e1a8b30
Revises: 7b3e9d4c1f20
Create Date: 2026-11-26 16:40:00.000000

"""
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "9c2f4e1a8b30"
down_revision: str | Sequence[str] | None = "7b3e9d4c1f20"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "gym_expenses",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("recorded_by_user_id", sa.Integer(), nullable=True),
        sa.Column("title", sa.String(length=150), nullable=False),
        sa.Column(
            "category",
            sa.Enum(
                "rent",
                "utilities",
                "equipment",
                "salaries",
                "supplies",
                "maintenance",
                "marketing",
                "other",
                name="expensecategory",
                native_enum=False,
            ),
            nullable=False,
        ),
        sa.Column("amount", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column("expense_date", sa.Date(), nullable=False),
        sa.Column("notes", sa.String(length=255), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("amount >= 0", name=op.f("ck_gym_expenses_non_negative_expense_amount")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_gym_expenses_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["recorded_by_user_id"], ["users.id"], name=op.f("fk_gym_expenses_recorded_by_user_id_users"), ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_gym_expenses")),
    )
    with op.batch_alter_table("gym_expenses", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_gym_expenses_gym_id"), ["gym_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_gym_expenses_recorded_by_user_id"), ["recorded_by_user_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_gym_expenses_category"), ["category"], unique=False)
        batch_op.create_index(batch_op.f("ix_gym_expenses_expense_date"), ["expense_date"], unique=False)

    op.create_table(
        "store_products",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column(
            "category",
            sa.Enum(
                "supplement",
                "drink",
                "snack",
                "gear",
                "other",
                name="productcategory",
                native_enum=False,
            ),
            nullable=False,
        ),
        sa.Column("description", sa.String(length=500), nullable=True),
        sa.Column("price", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column("stock_quantity", sa.Integer(), nullable=False),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("price >= 0", name=op.f("ck_store_products_non_negative_product_price")),
        sa.CheckConstraint("stock_quantity >= 0", name=op.f("ck_store_products_non_negative_product_stock")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_store_products_gym_id_gyms"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_store_products")),
    )
    with op.batch_alter_table("store_products", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_store_products_gym_id"), ["gym_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_products_name"), ["name"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_products_category"), ["category"], unique=False)

    op.create_table(
        "store_orders",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("member_id", sa.Integer(), nullable=True),
        sa.Column("product_id", sa.Integer(), nullable=True),
        sa.Column("product_name", sa.String(length=120), nullable=False),
        sa.Column(
            "product_category",
            sa.Enum(
                "supplement",
                "drink",
                "snack",
                "gear",
                "other",
                name="productcategory",
                native_enum=False,
            ),
            nullable=False,
        ),
        sa.Column("quantity", sa.Integer(), nullable=False),
        sa.Column("unit_price", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column("total_amount", sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column(
            "payment_method",
            sa.Enum("cash", "bank", "card", name="paymentmethod", native_enum=False),
            nullable=False,
        ),
        sa.Column(
            "status",
            sa.Enum("paid", "pending", "cancelled", name="storeorderstatus", native_enum=False),
            nullable=False,
        ),
        sa.Column("notes", sa.String(length=255), nullable=True),
        sa.Column("purchased_at", sa.DateTime(timezone=True), nullable=False),
        sa.CheckConstraint("quantity > 0", name=op.f("ck_store_orders_positive_order_quantity")),
        sa.CheckConstraint("unit_price >= 0", name=op.f("ck_store_orders_non_negative_order_unit_price")),
        sa.CheckConstraint("total_amount >= 0", name=op.f("ck_store_orders_non_negative_order_total")),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_store_orders_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["member_id"], ["members.id"], name=op.f("fk_store_orders_member_id_members"), ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["product_id"], ["store_products.id"], name=op.f("fk_store_orders_product_id_store_products"), ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_store_orders")),
    )
    with op.batch_alter_table("store_orders", schema=None) as batch_op:
        batch_op.create_index(batch_op.f("ix_store_orders_gym_id"), ["gym_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_orders_member_id"), ["member_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_orders_product_id"), ["product_id"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_orders_product_category"), ["product_category"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_orders_status"), ["status"], unique=False)
        batch_op.create_index(batch_op.f("ix_store_orders_purchased_at"), ["purchased_at"], unique=False)


def downgrade() -> None:
    op.drop_table("store_orders")
    op.drop_table("store_products")
    op.drop_table("gym_expenses")
