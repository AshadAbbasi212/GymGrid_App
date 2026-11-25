import enum


class UserRole(enum.StrEnum):
    SUPER_ADMIN = "super_admin"
    GYM_ADMIN = "gym_admin"
    MEMBER = "member"


class PaymentMethod(enum.StrEnum):
    CASH = "cash"
    BANK = "bank"
    CARD = "card"


class PaymentStatus(enum.StrEnum):
    PAID = "paid"
    PENDING = "pending"
    FAILED = "failed"


class RequestStatus(enum.StrEnum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"


class ReminderType(enum.StrEnum):
    EXPIRING_SOON = "expiring_soon"
    OVERDUE_FEE = "overdue_fee"
