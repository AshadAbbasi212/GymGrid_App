from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class LockerCreate(BaseModel):
    gym_id: int | None = None
    locker_number: str = Field(min_length=1, max_length=20)


class LockerUpdate(BaseModel):
    locker_number: str = Field(min_length=1, max_length=20)


class LockerAssignRequest(BaseModel):
    member_id: int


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
