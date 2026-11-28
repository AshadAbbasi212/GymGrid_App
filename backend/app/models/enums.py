import enum


class UserRole(enum.StrEnum):
    SUPER_ADMIN = "super_admin"
    GYM_ADMIN = "gym_admin"
    TRAINER = "trainer"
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


class ExpenseCategory(enum.StrEnum):
    RENT = "rent"
    UTILITIES = "utilities"
    EQUIPMENT = "equipment"
    SALARIES = "salaries"
    SUPPLIES = "supplies"
    MAINTENANCE = "maintenance"
    MARKETING = "marketing"
    OTHER = "other"


class ProductCategory(enum.StrEnum):
    SUPPLEMENT = "supplement"
    DRINK = "drink"
    SNACK = "snack"
    GEAR = "gear"
    OTHER = "other"


class StoreOrderStatus(enum.StrEnum):
    PAID = "paid"
    PENDING = "pending"
    CANCELLED = "cancelled"


class BookingStatus(enum.StrEnum):
    PENDING = "pending"
    CONFIRMED = "confirmed"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class FitnessGoal(enum.StrEnum):
    FAT_LOSS = "fat_loss"
    MUSCLE_GAIN = "muscle_gain"
    STRENGTH = "strength"
    ENDURANCE = "endurance"
    GENERAL_FITNESS = "general_fitness"


class ExperienceLevel(enum.StrEnum):
    BEGINNER = "beginner"
    INTERMEDIATE = "intermediate"
    ADVANCED = "advanced"
