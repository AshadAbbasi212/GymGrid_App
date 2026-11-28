from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import ReminderType


class AttendanceCheckInRequest(BaseModel):
    member_id: int
    notes: str | None = Field(default=None, max_length=255)


class AttendanceCheckOutRequest(BaseModel):
    member_id: int | None = None
    notes: str | None = Field(default=None, max_length=255)


class AttendanceSummaryRead(BaseModel):
    attendance_date: date
    total_visits: int
    currently_checked_in: int
    completed_sessions: int


class AttendanceRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    member_id: int
    gym_id: int
    member_name: str
    member_email: str
    plan_name: str | None = None
    attendance_date: date
    check_in_at: datetime
    check_out_at: datetime | None = None
    notes: str | None = None
    warnings: list[str] = Field(default_factory=list)


class ReminderLogRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    member_id: int
    gym_id: int
    member_name: str
    reminder_type: ReminderType
    recipient_email: str
    subject: str
    message: str
    is_read_by_member: bool = False
    is_read_by_admin: bool = False
    sent_at: datetime


class InAppNotificationRead(BaseModel):
    id: int
    reminder_type: str
    member_id: int
    member_name: str
    gym_id: int
    gym_name: str
    title: str
    message: str
    is_read: bool
    sent_at: datetime
    action_href: str


class InAppNotificationsResponse(BaseModel):
    unread_count: int
    items: list[InAppNotificationRead]


class NotificationMarkReadRequest(BaseModel):
    notification_id: int | None = None


class ReminderRunSummary(BaseModel):
    expiring_flagged: int
    overdue_flagged: int
    emails_sent: int
    skipped_recent: int


class MonthlyReportRow(BaseModel):
    month: str
    revenue_paid: Decimal
    membership_revenue: Decimal = Decimal("0.00")
    store_revenue: Decimal = Decimal("0.00")
    pending_amount: Decimal
    failed_amount: Decimal
    expenses_total: Decimal = Decimal("0.00")
    net_profit: Decimal = Decimal("0.00")
    payments_count: int
    store_orders_count: int = 0
    new_members: int
    attendance_check_ins: int


class PlanBreakdownRow(BaseModel):
    plan_id: int
    plan_name: str
    member_count: int
    active_count: int
    price: Decimal


class MonthlyReportRead(BaseModel):
    currency: str = "USD"
    months: list[MonthlyReportRow]
    plans: list[PlanBreakdownRow]
    total_revenue: Decimal
    membership_revenue: Decimal = Decimal("0.00")
    store_revenue: Decimal = Decimal("0.00")
    total_pending: Decimal
    total_expenses: Decimal = Decimal("0.00")
    net_profit: Decimal = Decimal("0.00")
    total_members: int
    active_members: int


class AuditLogRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    actor_user_id: int | None = None
    actor_username: str
    gym_id: int | None = None
    entity_type: str
    entity_id: int
    action: str
    summary: str
    changes_json: str | None = None
    created_at: datetime
