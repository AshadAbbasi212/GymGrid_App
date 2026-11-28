from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class LockerCreate(BaseModel):
    gym_id: int | None = None
    locker_number: str = Field(min_length=1, max_length=20)


class LockerUpdate(BaseModel):
    locker_number: str = Field(min_length=1, max_length=20)


class LockerAssignRequest(BaseModel):
    member_id: int


class LockerBulkCreate(BaseModel):
    gym_id: int | None = None
    count: int = Field(ge=1, le=500)
    prefix: str = Field(default="L-", max_length=10)
    start_number: int = Field(default=1, ge=1, le=99999)
    zero_pad: int = Field(default=2, ge=0, le=5)


class LockerRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    gym_id: int
    gym_name: str | None = None
    locker_number: str
    is_available: bool
    assigned_member_id: int | None = None
    assigned_member_name: str | None = None
    created_at: datetime
    updated_at: datetime


class LockerBulkCreateResponse(BaseModel):
    created_count: int
    skipped_count: int
    first_locker_number: str | None = None
    last_locker_number: str | None = None
    message: str
    created_lockers: list[LockerRead] = Field(default_factory=list)
