from datetime import datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field

from app.models.enums import RequestStatus
from app.schemas.plan import MembershipPlanRead


class GymCreate(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    address: str = Field(min_length=3, max_length=500)
    contact_number: str = Field(min_length=5, max_length=20)
    is_active: bool = True


class GymUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=100)
    address: str | None = Field(default=None, min_length=3, max_length=500)
    contact_number: str | None = Field(default=None, min_length=5, max_length=20)
    is_active: bool | None = None


class GymRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    address: str
    contact_number: str
    is_active: bool
    created_at: datetime
    updated_at: datetime
    member_count: int = 0
    plan_count: int = 0
    locker_count: int = 0
    admin_count: int = 0


class PublicGymWithPlans(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    address: str
    contact_number: str
    plans: list[MembershipPlanRead] = Field(default_factory=list)


class GymAdminCreate(BaseModel):
    username: str = Field(min_length=3, max_length=150, pattern=r"^[a-zA-Z0-9_.-]+$")
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    first_name: str = Field(min_length=1, max_length=150)
    last_name: str = Field(min_length=1, max_length=150)
    phone: str = Field(default="", max_length=20)
    address: str = Field(default="", max_length=500)
    gym_id: int


class GymAdminUpdate(BaseModel):
    gym_id: int | None = None
    first_name: str | None = Field(default=None, min_length=1, max_length=150)
    last_name: str | None = Field(default=None, min_length=1, max_length=150)
    phone: str | None = Field(default=None, max_length=20)
    address: str | None = Field(default=None, max_length=500)
    is_active: bool | None = None


class GymAdminRead(BaseModel):
    id: int
    user_id: int
    gym_id: int
    gym_name: str
    username: str
    email: str
    first_name: str
    last_name: str
    full_name: str
    phone: str
    is_active: bool
    created_at: datetime


class GymRequestCreate(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    phone: str = Field(min_length=5, max_length=20)
    message: str = Field(min_length=5, max_length=2000)


class GymRequestUpdate(BaseModel):
    status: RequestStatus


class GymRequestRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    email: str
    phone: str
    message: str
    status: RequestStatus
    created_at: datetime
    updated_at: datetime
