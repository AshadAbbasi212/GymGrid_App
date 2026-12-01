from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field, field_validator


def _normalize_currency(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip().upper()
    if len(cleaned) < 3 or len(cleaned) > 10 or not cleaned.isalpha():
        raise ValueError("Currency must be a valid ISO code (e.g. USD, PKR, EUR).")
    return cleaned


class GymCreate(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    address: str = Field(min_length=3, max_length=500)
    contact_number: str = Field(min_length=5, max_length=20)
    currency: str = Field(default="USD", min_length=3, max_length=10)
    is_active: bool = True

    @field_validator("currency")
    @classmethod
    def check_currency(cls, v: str) -> str:
        return _normalize_currency(v) or "USD"


class GymUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=100)
    address: str | None = Field(default=None, min_length=3, max_length=500)
    contact_number: str | None = Field(default=None, min_length=5, max_length=20)
    currency: str | None = Field(default=None, min_length=3, max_length=10)
    is_active: bool | None = None

    @field_validator("currency")
    @classmethod
    def check_currency(cls, v: str | None) -> str | None:
        return _normalize_currency(v)


class GymRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    address: str
    contact_number: str
    currency: str = "USD"
    is_active: bool
    created_at: datetime
    updated_at: datetime
    member_count: int = 0
    plan_count: int = 0
    locker_count: int = 0
    admin_count: int = 0
