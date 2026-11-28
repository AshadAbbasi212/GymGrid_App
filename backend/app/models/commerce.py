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
)
from sqlalchemy import Enum as SAEnum
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import (
    ExpenseCategory,
    PaymentMethod,
    ProductCategory,
    StoreOrderStatus,
)

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.membership import Member
    from app.models.user import User


def utcnow() -> datetime:
    return datetime.now(UTC)


def today_utc() -> date:
    return datetime.now(UTC).date()


class GymExpense(Base):
    __tablename__ = "gym_expenses"
    __table_args__ = (CheckConstraint("amount >= 0", name="non_negative_expense_amount"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    recorded_by_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), index=True, nullable=True
    )
    title: Mapped[str] = mapped_column(String(150), nullable=False)
    category: Mapped[ExpenseCategory] = mapped_column(
        SAEnum(ExpenseCategory, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=ExpenseCategory.OTHER,
        nullable=False,
        index=True,
    )
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    expense_date: Mapped[date] = mapped_column(
        Date, default=today_utc, nullable=False, index=True
    )
    notes: Mapped[str | None] = mapped_column(String(255), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow, nullable=False
    )

    gym: Mapped["Gym"] = relationship()
    recorded_by: Mapped["User | None"] = relationship()


class StoreProduct(Base):
    __tablename__ = "store_products"
    __table_args__ = (
        CheckConstraint("price >= 0", name="non_negative_product_price"),
        CheckConstraint("stock_quantity >= 0", name="non_negative_product_stock"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    name: Mapped[str] = mapped_column(String(120), nullable=False, index=True)
    category: Mapped[ProductCategory] = mapped_column(
        SAEnum(ProductCategory, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=ProductCategory.SUPPLEMENT,
        nullable=False,
        index=True,
    )
    description: Mapped[str | None] = mapped_column(String(500), nullable=True)
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    stock_quantity: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow, nullable=False
    )

    gym: Mapped["Gym"] = relationship()


class StoreOrder(Base):
    __tablename__ = "store_orders"
    __table_args__ = (
        CheckConstraint("quantity > 0", name="positive_order_quantity"),
        CheckConstraint("unit_price >= 0", name="non_negative_order_unit_price"),
        CheckConstraint("total_amount >= 0", name="non_negative_order_total"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    gym_id: Mapped[int] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), index=True, nullable=False
    )
    member_id: Mapped[int | None] = mapped_column(
        ForeignKey("members.id", ondelete="SET NULL"), index=True, nullable=True
    )
    product_id: Mapped[int | None] = mapped_column(
        ForeignKey("store_products.id", ondelete="SET NULL"), index=True, nullable=True
    )
    product_name: Mapped[str] = mapped_column(String(120), nullable=False)
    product_category: Mapped[ProductCategory] = mapped_column(
        SAEnum(ProductCategory, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=ProductCategory.SUPPLEMENT,
        nullable=False,
        index=True,
    )
    quantity: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    unit_price: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    total_amount: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    payment_method: Mapped[PaymentMethod] = mapped_column(
        SAEnum(PaymentMethod, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=PaymentMethod.CARD,
        nullable=False,
    )
    status: Mapped[StoreOrderStatus] = mapped_column(
        SAEnum(StoreOrderStatus, values_callable=lambda x: [e.value for e in x], native_enum=False),
        default=StoreOrderStatus.PAID,
        nullable=False,
        index=True,
    )
    notes: Mapped[str | None] = mapped_column(String(255), nullable=True)
    purchased_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, nullable=False, index=True
    )

    gym: Mapped["Gym"] = relationship()
    member: Mapped["Member | None"] = relationship()
    product: Mapped["StoreProduct | None"] = relationship()
