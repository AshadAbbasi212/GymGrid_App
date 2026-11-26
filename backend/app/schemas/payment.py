from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import PaymentMethod, PaymentStatus


class PaymentCreate(BaseModel):
    member_id: int
    amount: Decimal = Field(ge=0, decimal_places=2)
    payment_date: date | None = None
    due_date: date | None = None
    payment_method: PaymentMethod = PaymentMethod.CASH
    status: PaymentStatus = PaymentStatus.PAID
    notes: str | None = Field(default=None, max_length=255)


class PaymentUpdate(BaseModel):
    amount: Decimal | None = Field(default=None, ge=0, decimal_places=2)
    payment_date: date | None = None
    due_date: date | None = None
    payment_method: PaymentMethod | None = None
    status: PaymentStatus | None = None
    notes: str | None = Field(default=None, max_length=255)


class PaymentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    member_id: int
    gym_id: int
    gym_name: str | None = None
    gym_currency: str = "USD"
    member_name: str | None = None
    member_email: str | None = None
    amount: Decimal
    payment_date: date
    due_date: date | None = None
    is_overdue: bool = False
    payment_method: PaymentMethod
    status: PaymentStatus
    notes: str | None = None
    created_at: datetime
    updated_at: datetime


class OverdueFeeRead(BaseModel):
    member_id: int
    gym_id: int
    gym_name: str
    gym_currency: str = "USD"
    member_name: str
    member_email: str
    phone: str
    plan_name: str | None = None
    amount_due: Decimal
    due_date: date
    days_overdue: int
    latest_payment_status: PaymentStatus | None = None
