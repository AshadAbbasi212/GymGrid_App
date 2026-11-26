from decimal import Decimal

from pydantic import BaseModel


class DashboardStatsRead(BaseModel):
    total_members: int
    active_members: int
    inactive_members: int
    pending_activation_count: int = 0
    expiring_soon: int
    expired_members: int
    currency: str = "USD"
    revenue_this_month: Decimal
    pending_payments_count: int
    pending_payments_amount: Decimal
    unpaid_or_overdue_count: int
    total_lockers: int
    available_lockers: int
    occupied_lockers: int
    total_plans: int
    total_gyms: int | None = None
    total_gym_admins: int | None = None
    pending_gym_requests: int | None = None
