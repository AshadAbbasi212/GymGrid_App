from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field


class MembershipPlanCreate(BaseModel):
    gym_id: int | None = None
    name: str = Field(min_length=2, max_length=100)
    price: Decimal = Field(ge=0, decimal_places=2)
    duration_in_days: int = Field(gt=0, le=3650)
    description: str | None = Field(default=None, max_length=1000)
    is_active: bool = True


class MembershipPlanUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=100)
    price: Decimal | None = Field(default=None, ge=0, decimal_places=2)
    duration_in_days: int | None = Field(default=None, gt=0, le=3650)
    description: str | None = Field(default=None, max_length=1000)
    is_active: bool | None = None


class MembershipPlanRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    gym_name: str | None = None
    gym_currency: str = "USD"
    name: str
    price: Decimal
    duration_in_days: int
    description: str | None = None
    is_active: bool
    created_at: datetime
    updated_at: datetime
