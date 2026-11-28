"""Idempotent seed script for GymGrid development & demo environments."""

import sys
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models.coaching import (
    MemberBodyProfile,
    Trainer,
    TrainerAvailability,
    TrainerBooking,
    WorkoutLog,
)
from app.models.commerce import GymExpense, StoreOrder, StoreProduct
from app.models.enums import (
    BookingStatus,
    ExpenseCategory,
    ExperienceLevel,
    FitnessGoal,
    PaymentMethod,
    PaymentStatus,
    ProductCategory,
    RequestStatus,
    StoreOrderStatus,
    UserRole,
)
from app.models.gym import Gym, GymAdmin, GymRequest
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.payment import Payment
from app.models.user import User


def get_or_create_user(
    db: Session,
    *,
    username: str,
    email: str,
    password: str,
    first_name: str,
    last_name: str,
    role: UserRole,
    phone: str = "",
    address: str = "",
) -> User:
    user = db.scalar(select(User).where(User.username == username))
    if user is not None:
        return user
    user = User(
        username=username,
        email=email,
        hashed_password=hash_password(password),
        first_name=first_name,
        last_name=last_name,
        role=role,
        phone=phone,
        address=address,
        is_active=True,
    )
    db.add(user)
    db.flush()
    return user


def seed_database() -> None:
    today = datetime.now(UTC).date()
    with SessionLocal() as db:
        # 1. Super Admin
        get_or_create_user(
            db,
            username="superadmin",
            email="superadmin@gymgrid.example.com",
            password="SuperAdmin123!",
            first_name="System",
            last_name="Administrator",
            role=UserRole.SUPER_ADMIN,
            phone="+1-555-0100",
            address="GymGrid HQ",
        )

        # 2. Sample Gyms
        iron_peak = db.scalar(select(Gym).where(Gym.name == "Iron Peak Fitness"))
        if iron_peak is None:
            iron_peak = Gym(
                name="Iron Peak Fitness",
                address="420 Summit Ave, Downtown",
                contact_number="+1-555-0142",
                is_active=True,
            )
            db.add(iron_peak)
            db.flush()

        urban_core = db.scalar(select(Gym).where(Gym.name == "Urban Core Gym"))
        if urban_core is None:
            urban_core = Gym(
                name="Urban Core Gym",
                address="88 Harbor Blvd, Westside",
                contact_number="+1-555-0188",
                is_active=True,
            )
            db.add(urban_core)
            db.flush()

        # 3. Gym Admins
        admin1_user = get_or_create_user(
            db,
            username="admin_ironpeak",
            email="admin.ironpeak@gymgrid.example.com",
            password="GymAdmin123!",
            first_name="Maya",
            last_name="Lin",
            role=UserRole.GYM_ADMIN,
            phone="+1-555-0143",
            address="420 Summit Ave",
        )
        if db.scalar(select(GymAdmin).where(GymAdmin.user_id == admin1_user.id)) is None:
            db.add(GymAdmin(user_id=admin1_user.id, gym_id=iron_peak.id))

        admin2_user = get_or_create_user(
            db,
            username="admin_urbancore",
            email="admin.urbancore@gymgrid.example.com",
            password="GymAdmin123!",
            first_name="Devon",
            last_name="Brooks",
            role=UserRole.GYM_ADMIN,
            phone="+1-555-0189",
            address="88 Harbor Blvd",
        )
        if db.scalar(select(GymAdmin).where(GymAdmin.user_id == admin2_user.id)) is None:
            db.add(GymAdmin(user_id=admin2_user.id, gym_id=urban_core.id))

        # 4. Membership Plans
        def ensure_plan(
            gym: Gym, name: str, price: Decimal, days: int, description: str
        ) -> MembershipPlan:
            plan = db.scalar(
                select(MembershipPlan).where(
                    MembershipPlan.gym_id == gym.id, MembershipPlan.name == name
                )
            )
            if plan is None:
                plan = MembershipPlan(
                    gym_id=gym.id,
                    name=name,
                    price=price,
                    duration_in_days=days,
                    description=description,
                    is_active=True,
                )
                db.add(plan)
                db.flush()
            return plan

        ip_monthly = ensure_plan(
            iron_peak,
            "Monthly Pass",
            Decimal("49.99"),
            30,
            "Full floor access, cardio zone, and locker room amenities.",
        )
        ip_quarterly = ensure_plan(
            iron_peak,
            "Quarterly Pro",
            Decimal("135.00"),
            90,
            "All-access pass plus 2 personal training check-ins.",
        )
        ip_annual = ensure_plan(
            iron_peak,
            "Annual Elite",
            Decimal("499.00"),
            365,
            "Year-round unlimited access with priority locker eligibility.",
        )

        uc_monthly = ensure_plan(
            urban_core,
            "Starter Monthly",
            Decimal("39.00"),
            30,
            "Standard gym access during regular operating hours.",
        )
        ensure_plan(
            urban_core,
            "Six Month Flex",
            Decimal("210.00"),
            180,
            "Extended membership with guest passes.",
        )

        # 5. Lockers
        def ensure_locker(gym: Gym, number: str) -> Locker:
            locker = db.scalar(
                select(Locker).where(Locker.gym_id == gym.id, Locker.locker_number == number)
            )
            if locker is None:
                locker = Locker(gym_id=gym.id, locker_number=number, is_available=True)
                db.add(locker)
                db.flush()
            return locker

        ip_l1 = ensure_locker(iron_peak, "IP-01")
        ip_l2 = ensure_locker(iron_peak, "IP-02")
        ensure_locker(iron_peak, "IP-03")
        ensure_locker(iron_peak, "IP-04")

        uc_l1 = ensure_locker(urban_core, "UC-01")
        ensure_locker(urban_core, "UC-02")

        # 6. Demo Members + Payments
        def ensure_member(
            *,
            username: str,
            email: str,
            first_name: str,
            last_name: str,
            phone: str,
            address: str,
            gym: Gym,
            plan: MembershipPlan,
            start_date,
            end_date,
            is_active: bool,
            payment_status: PaymentStatus,
            payment_method: PaymentMethod,
            locker: Locker | None = None,
        ) -> Member:
            user = get_or_create_user(
                db,
                username=username,
                email=email,
                password="Member123!",
                first_name=first_name,
                last_name=last_name,
                role=UserRole.MEMBER,
                phone=phone,
                address=address,
            )
            member = db.scalar(select(Member).where(Member.user_id == user.id))
            if member is None:
                member = Member(
                    user_id=user.id,
                    gym_id=gym.id,
                    membership_plan_id=plan.id,
                    start_date=start_date,
                    end_date=end_date,
                    is_active=is_active,
                )
                db.add(member)
                db.flush()
                db.add(
                    Payment(
                        member_id=member.id,
                        gym_id=gym.id,
                        amount=plan.price,
                        payment_date=start_date,
                        payment_method=payment_method,
                        status=payment_status,
                        notes=f"Seed payment for {plan.name}",
                    )
                )
                if locker is not None and locker.is_available:
                    locker.assigned_member_id = member.id
                    locker.is_available = False
                    db.add(locker)
            return member

        ensure_member(
            username="alex_member",
            email="alex@example.com",
            first_name="Alex",
            last_name="Rivera",
            phone="+1-555-0201",
            address="12 Oak Street",
            gym=iron_peak,
            plan=ip_annual,
            start_date=today - timedelta(days=20),
            end_date=today + timedelta(days=345),
            is_active=True,
            payment_status=PaymentStatus.PAID,
            payment_method=PaymentMethod.BANK,
            locker=ip_l1,
        )
        ensure_member(
            username="sara_member",
            email="sara@example.com",
            first_name="Sara",
            last_name="Chen",
            phone="+1-555-0202",
            address="77 Pine Lane",
            gym=iron_peak,
            plan=ip_monthly,
            start_date=today - timedelta(days=26),
            end_date=today + timedelta(days=4),
            is_active=True,
            payment_status=PaymentStatus.PAID,
            payment_method=PaymentMethod.CASH,
            locker=ip_l2,
        )
        ensure_member(
            username="omar_member",
            email="omar@example.com",
            first_name="Omar",
            last_name="Farooq",
            phone="+1-555-0203",
            address="91 Cedar Road",
            gym=iron_peak,
            plan=ip_quarterly,
            start_date=today - timedelta(days=100),
            end_date=today - timedelta(days=10),
            is_active=False,
            payment_status=PaymentStatus.PENDING,
            payment_method=PaymentMethod.CASH,
        )
        ensure_member(
            username="nina_member",
            email="nina@example.com",
            first_name="Nina",
            last_name="Patel",
            phone="+1-555-0204",
            address="310 Harbor View",
            gym=urban_core,
            plan=uc_monthly,
            start_date=today - timedelta(days=5),
            end_date=today + timedelta(days=25),
            is_active=True,
            payment_status=PaymentStatus.PAID,
            payment_method=PaymentMethod.CARD,
            locker=uc_l1,
        )

        # 7. Sample Gym Request
        if db.scalar(select(GymRequest.id).limit(1)) is None:
            db.add(
                GymRequest(
                    name="Summit Barbell Club",
                    email="owner@summitbarbell.example.com",
                    phone="+1-555-0301",
                    message="Looking to onboard our 2-location strength studio onto GymGrid.",
                    status=RequestStatus.PENDING,
                )
            )

        # 8. Sample Store Products (Supplements, Drinks & Snacks)
        def ensure_product(
            gym: Gym,
            name: str,
            category: ProductCategory,
            price: Decimal,
            stock: int,
            description: str,
        ) -> StoreProduct:
            prod = db.scalar(
                select(StoreProduct).where(StoreProduct.gym_id == gym.id, StoreProduct.name == name)
            )
            if prod is None:
                prod = StoreProduct(
                    gym_id=gym.id,
                    name=name,
                    category=category,
                    price=price,
                    stock_quantity=stock,
                    description=description,
                    is_active=True,
                )
                db.add(prod)
                db.flush()
            return prod

        whey = ensure_product(
            iron_peak,
            "Whey Protein Isolate Shake",
            ProductCategory.SUPPLEMENT,
            Decimal("4.50"),
            32,
            "Cold-filtered chocolate or vanilla post-workout protein shake (30g protein).",
        )
        ensure_product(
            iron_peak,
            "Creatine Monohydrate Tub (300g)",
            ProductCategory.SUPPLEMENT,
            Decimal("29.99"),
            14,
            "Micronized pure creatine monohydrate — 60 servings.",
        )
        hydro = ensure_product(
            iron_peak,
            "Electrolyte Hydration Drink",
            ProductCategory.DRINK,
            Decimal("3.25"),
            48,
            "Chilled zero-sugar citrus electrolyte recovery drink (500ml).",
        )
        ensure_product(
            iron_peak,
            "BCAA Sparkling Energy Can",
            ProductCategory.DRINK,
            Decimal("3.75"),
            36,
            "Sugar-free amino energy drink for pre-workout focus.",
        )
        ensure_product(
            iron_peak,
            "Almond Crunch Protein Bar",
            ProductCategory.SNACK,
            Decimal("3.50"),
            40,
            "High-protein dark chocolate almond energy bar (20g protein).",
        )
        ensure_product(
            urban_core,
            "Pre-Workout Booster Shot",
            ProductCategory.SUPPLEMENT,
            Decimal("4.00"),
            25,
            "Single-serve nitric oxide & beta-alanine shot.",
        )
        ensure_product(
            urban_core,
            "Chilled Mineral Water",
            ProductCategory.DRINK,
            Decimal("1.50"),
            60,
            "750ml spring mineral water bottle.",
        )

        # 9. Sample Gym Expenses & Store Orders
        if db.scalar(select(GymExpense.id).limit(1)) is None:
            db.add_all(
                [
                    GymExpense(
                        gym_id=iron_peak.id,
                        recorded_by_user_id=admin1_user.id,
                        title="Monthly Studio Lease",
                        category=ExpenseCategory.RENT,
                        amount=Decimal("240.00"),
                        expense_date=today - timedelta(days=5),
                        notes="Downtown suite lease installment",
                    ),
                    GymExpense(
                        gym_id=iron_peak.id,
                        recorded_by_user_id=admin1_user.id,
                        title="HVAC & Electricity Bill",
                        category=ExpenseCategory.UTILITIES,
                        amount=Decimal("68.50"),
                        expense_date=today - timedelta(days=2),
                        notes="Monthly climate control & lighting",
                    ),
                    GymExpense(
                        gym_id=iron_peak.id,
                        recorded_by_user_id=admin1_user.id,
                        title="Supplement Bar Restock",
                        category=ExpenseCategory.SUPPLIES,
                        amount=Decimal("55.00"),
                        expense_date=today - timedelta(days=1),
                        notes="Whey shakes and protein bar inventory restock",
                    ),
                ]
            )

        if db.scalar(select(StoreOrder.id).limit(1)) is None:
            sara = db.scalar(
                select(Member).join(Member.user).where(User.email == "sara@example.com")
            )
            alex = db.scalar(
                select(Member).join(Member.user).where(User.email == "alex@example.com")
            )
            if sara is not None:
                db.add(
                    StoreOrder(
                        gym_id=iron_peak.id,
                        member_id=sara.id,
                        product_id=whey.id,
                        product_name=whey.name,
                        product_category=whey.category,
                        quantity=2,
                        unit_price=whey.price,
                        total_amount=(whey.price * 2),
                        payment_method=PaymentMethod.CARD,
                        status=StoreOrderStatus.PAID,
                        notes="Post-session counter purchase",
                    )
                )
            if alex is not None:
                db.add(
                    StoreOrder(
                        gym_id=iron_peak.id,
                        member_id=alex.id,
                        product_id=hydro.id,
                        product_name=hydro.name,
                        product_category=hydro.category,
                        quantity=1,
                        unit_price=hydro.price,
                        total_amount=hydro.price,
                        payment_method=PaymentMethod.CASH,
                        status=StoreOrderStatus.PAID,
                        notes="Cardio session drink",
                    )
                )

        # 10. Sample Trainers, Availability, Bookings, Body Profile & Workout Logs
        marcus_user = get_or_create_user(
            db,
            username="coach_marcus",
            email="marcus@ironpeak.example.com",
            password="Trainer123!",
            first_name="Marcus",
            last_name="Vance",
            role=UserRole.TRAINER,
            phone="+1-555-0401",
            address="420 Summit Ave",
        )
        marcus_trainer = db.scalar(select(Trainer).where(Trainer.user_id == marcus_user.id))
        if marcus_trainer is None:
            marcus_trainer = Trainer(
                user_id=marcus_user.id,
                gym_id=iron_peak.id,
                specialty="Strength & Hypertrophy",
                bio="CSCS-certified powerbuilding coach with 7 years of barbell and body recomposition coaching.",
                hourly_rate=Decimal("45.00"),
                experience_years=7,
                is_available_for_booking=True,
            )
            db.add(marcus_trainer)
            db.flush()
            for day in range(5):
                db.add(
                    TrainerAvailability(
                        trainer_id=marcus_trainer.id,
                        gym_id=iron_peak.id,
                        day_of_week=day,
                        start_time="08:00",
                        end_time="17:00",
                        is_active=True,
                    )
                )

        elena_user = get_or_create_user(
            db,
            username="coach_elena",
            email="elena@ironpeak.example.com",
            password="Trainer123!",
            first_name="Elena",
            last_name="Rostova",
            role=UserRole.TRAINER,
            phone="+1-555-0402",
            address="420 Summit Ave",
        )
        elena_trainer = db.scalar(select(Trainer).where(Trainer.user_id == elena_user.id))
        if elena_trainer is None:
            elena_trainer = Trainer(
                user_id=elena_user.id,
                gym_id=iron_peak.id,
                specialty="Fat Loss, HIIT & Mobility",
                bio="Former track athlete specializing in metabolic conditioning and injury-free mobility.",
                hourly_rate=Decimal("40.00"),
                experience_years=5,
                is_available_for_booking=True,
            )
            db.add(elena_trainer)
            db.flush()
            for day in (1, 3, 5):
                db.add(
                    TrainerAvailability(
                        trainer_id=elena_trainer.id,
                        gym_id=iron_peak.id,
                        day_of_week=day,
                        start_time="10:00",
                        end_time="19:00",
                        is_active=True,
                    )
                )

        sara_m = db.scalar(select(Member).join(Member.user).where(User.email == "sara@example.com"))
        if sara_m is not None:
            if sara_m.assigned_trainer_id is None:
                sara_m.assigned_trainer_id = marcus_trainer.id
                db.add(sara_m)
            if db.scalar(select(MemberBodyProfile).where(MemberBodyProfile.member_id == sara_m.id)) is None:
                db.add(
                    MemberBodyProfile(
                        member_id=sara_m.id,
                        weight_kg=Decimal("61.50"),
                        height_cm=Decimal("168.00"),
                        age=26,
                        fitness_goal=FitnessGoal.MUSCLE_GAIN,
                        experience_level=ExperienceLevel.INTERMEDIATE,
                        workout_days_per_week=4,
                        injuries_or_notes="Slight left knee sensitivity on deep plyometrics",
                        bmi=Decimal("21.8"),
                        bmi_category="Normal Weight",
                    )
                )
            if db.scalar(select(WorkoutLog.id).where(WorkoutLog.member_id == sara_m.id).limit(1)) is None:
                db.add_all(
                    [
                        WorkoutLog(
                            member_id=sara_m.id,
                            gym_id=iron_peak.id,
                            workout_date=today - timedelta(days=1),
                            workout_type="Leg Day",
                            muscle_groups="Quads, Hamstrings, Glutes",
                            exercises_summary="Goblet Squat 4x10, Romanian Deadlift 3x10, Calf Raises 4x15",
                            duration_minutes=50,
                            calories_burned=390,
                            notes="Felt strong on RDLs",
                        ),
                        WorkoutLog(
                            member_id=sara_m.id,
                            gym_id=iron_peak.id,
                            workout_date=today - timedelta(days=3),
                            workout_type="Chest Day",
                            muscle_groups="Chest, Shoulders, Triceps",
                            exercises_summary="Incline DB Press 4x10, Cable Fly 3x12, Rope Pushdown 3x12",
                            duration_minutes=45,
                            calories_burned=320,
                        ),
                    ]
                )
            if db.scalar(select(TrainerBooking.id).where(TrainerBooking.member_id == sara_m.id).limit(1)) is None:
                db.add(
                    TrainerBooking(
                        gym_id=iron_peak.id,
                        trainer_id=marcus_trainer.id,
                        member_id=sara_m.id,
                        session_date=today + timedelta(days=2),
                        start_time="10:00",
                        duration_minutes=60,
                        status=BookingStatus.CONFIRMED,
                        goal_notes="Form check on squat depth and upper push progression",
                        trainer_notes="Confirmed! Bring lifting straps.",
                        is_read_by_trainer=True,
                        is_read_by_member=False,
                    )
                )

        db.commit()
    print("Seed completed successfully.")


if __name__ == "__main__":
    seed_database()
