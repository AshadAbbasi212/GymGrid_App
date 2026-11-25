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
from app.models.enums import PaymentMethod, PaymentStatus, RequestStatus, UserRole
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

        db.commit()
    print("Seed completed successfully.")


if __name__ == "__main__":
    seed_database()
