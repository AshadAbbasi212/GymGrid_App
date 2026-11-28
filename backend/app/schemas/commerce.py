from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import (
    ExpenseCategory,
    PaymentMethod,
    ProductCategory,
    StoreOrderStatus,
)


class GymExpenseCreate(BaseModel):
    title: str = Field(min_length=2, max_length=150)
    category: ExpenseCategory = ExpenseCategory.OTHER
    amount: Decimal = Field(ge=0, le=99999999)
    expense_date: date | None = None
    notes: str | None = Field(default=None, max_length=255)


class GymExpenseUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=2, max_length=150)
    category: ExpenseCategory | None = None
    amount: Decimal | None = Field(default=None, ge=0, le=99999999)
    expense_date: date | None = None
    notes: str | None = Field(default=None, max_length=255)


class GymExpenseRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    recorded_by_user_id: int | None = None
    recorded_by_name: str | None = None
    gym_currency: str = "USD"
    title: str
    category: ExpenseCategory
    amount: Decimal
    expense_date: date
    notes: str | None = None
    created_at: datetime
    updated_at: datetime


class StoreProductCreate(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    category: ProductCategory = ProductCategory.SUPPLEMENT
    description: str | None = Field(default=None, max_length=500)
    price: Decimal = Field(ge=0, le=9999999)
    stock_quantity: int = Field(default=0, ge=0, le=1000000)
    is_active: bool = True


class StoreProductUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    category: ProductCategory | None = None
    description: str | None = Field(default=None, max_length=500)
    price: Decimal | None = Field(default=None, ge=0, le=9999999)
    stock_quantity: int | None = Field(default=None, ge=0, le=1000000)
    is_active: bool | None = None


class StoreProductRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    gym_name: str | None = None
    gym_currency: str = "USD"
    name: str
    category: ProductCategory
    description: str | None = None
    price: Decimal
    stock_quantity: int
    is_active: bool
    created_at: datetime
    updated_at: datetime


class StoreOrderCreate(BaseModel):
    product_id: int
    quantity: int = Field(default=1, ge=1, le=500)
    member_id: int | None = None
    payment_method: PaymentMethod = PaymentMethod.CARD
    status: StoreOrderStatus | None = None
    notes: str | None = Field(default=None, max_length=255)


class StoreOrderUpdate(BaseModel):
    status: StoreOrderStatus
    notes: str | None = Field(default=None, max_length=255)


class StoreOrderRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    gym_name: str | None = None
    gym_currency: str = "USD"
    member_id: int | None = None
    member_name: str | None = None
    member_email: str | None = None
    product_id: int | None = None
    product_name: str
    product_category: ProductCategory
    quantity: int
    unit_price: Decimal
    total_amount: Decimal
    payment_method: PaymentMethod
    status: StoreOrderStatus
    notes: str | None = None
    purchased_at: datetime
