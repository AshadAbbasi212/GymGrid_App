from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from app.core.security import validate_password_strength
from app.models.enums import PaymentMethod, PaymentStatus
from app.schemas.auth import UserRead
from app.schemas.locker import LockerRead
from app.schemas.payment import PaymentRead
from app.schemas.plan import MembershipPlanRead


class MemberCreate(BaseModel):
    gym_id: int | None = None
    username: str = Field(min_length=3, max_length=150, pattern=r"^[a-zA-Z0-9_.-]+$")
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    first_name: str = Field(min_length=1, max_length=150)
    last_name: str = Field(min_length=1, max_length=150)
    phone: str = Field(default="", max_length=20)
    address: str = Field(default="", max_length=500)
    membership_plan_id: int | None = None
    locker_id: int | None = None
    assigned_trainer_id: int | None = None
    start_date: date | None = None
    end_date: date | None = None
    is_active: bool = True
    create_initial_payment: bool = True
    payment_method: PaymentMethod = PaymentMethod.CASH
    payment_status: PaymentStatus = PaymentStatus.PENDING

    @field_validator("password")
    @classmethod
    def check_password_strength(cls, v: str) -> str:
        return validate_password_strength(v)


class MemberUpdate(BaseModel):
    first_name: str | None = Field(default=None, min_length=1, max_length=150)
    last_name: str | None = Field(default=None, min_length=1, max_length=150)
    phone: str | None = Field(default=None, max_length=20)
    address: str | None = Field(default=None, max_length=500)
    membership_plan_id: int | None = None
    assigned_trainer_id: int | None = None
    start_date: date | None = None
    end_date: date | None = None
    is_active: bool | None = None


class MemberAssignPlanRequest(BaseModel):
    membership_plan_id: int
    start_date: date | None = None
    end_date: date | None = None
    is_active: bool | None = None
    create_payment: bool = True
    payment_method: PaymentMethod = PaymentMethod.CASH
    payment_status: PaymentStatus = PaymentStatus.PENDING


class MemberOnboardRequest(BaseModel):
    gym_id: int
    membership_plan_id: int
    phone: str = Field(min_length=5, max_length=20)
    address: str = Field(min_length=3, max_length=500)
    payment_method: PaymentMethod = PaymentMethod.CASH


class MemberChangePlanRequest(BaseModel):
    gym_id: int
    membership_plan_id: int
    payment_method: PaymentMethod = PaymentMethod.CASH


class MemberRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: int
    gym_id: int
    gym_name: str
    gym_currency: str = "USD"
    username: str
    email: str
    first_name: str
    last_name: str
    full_name: str
    phone: str
    address: str
    membership_plan_id: int | None
    membership_plan_name: str | None
    membership_plan_price: str | None
    membership_plan_duration_days: int | None
    start_date: date | None
    end_date: date | None
    due_date: date | None = None
    is_active: bool
    is_expired: bool
    is_overdue: bool = False
    days_remaining: int | None
    latest_payment_status: PaymentStatus | None = None
    locker_id: int | None = None
    locker_number: str | None = None
    assigned_trainer_id: int | None = None
    assigned_trainer_name: str | None = None
    assigned_trainer_specialty: str | None = None
    created_at: datetime
    updated_at: datetime


class MemberDetailRead(MemberRead):
    plan: MembershipPlanRead | None = None
    locker: LockerRead | None = None
    payments: list[PaymentRead] = Field(default_factory=list)


class MemberSelfProfileRead(BaseModel):
    user: UserRead
    member: MemberDetailRead | None = None
