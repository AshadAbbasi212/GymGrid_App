from collections.abc import Generator
from datetime import UTC, datetime, timedelta
from decimal import Decimal

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event
from sqlalchemy.orm import Session, sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.config import settings
from app.core.rate_limit import limiter
from app.core.security import hash_password
from app.db.base import Base
from app.db.session import get_db
from app.main import app
from app.models.enums import PaymentMethod, PaymentStatus, UserRole
from app.models.gym import Gym, GymAdmin
from app.models.locker import Locker
from app.models.membership import Member, MembershipPlan
from app.models.payment import Payment
from app.models.user import User


@pytest.fixture()
def db_session() -> Generator[Session, None, None]:
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )

    @event.listens_for(engine, "connect")
    def _enable_fk(dbapi_connection, _connection_record) -> None:
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    Base.metadata.create_all(bind=engine)
    TestingSessionLocal = sessionmaker(bind=engine, autocommit=False, autoflush=False)
    session = TestingSessionLocal()
    try:
        yield session
    finally:
        session.close()
        Base.metadata.drop_all(bind=engine)


@pytest.fixture()
def client(db_session: Session) -> Generator[TestClient, None, None]:
    def _override_get_db() -> Generator[Session, None, None]:
        yield db_session

    prev_scheduler = settings.ENABLE_SCHEDULER
    settings.ENABLE_SCHEDULER = False
    limiter.clear()
    app.dependency_overrides[get_db] = _override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()
    limiter.clear()
    settings.ENABLE_SCHEDULER = prev_scheduler


def login_and_get_headers(client: TestClient, username: str, password: str) -> dict[str, str]:
    resp = client.post(
        "/api/v1/auth/login",
        json={"username": username, "password": password},
    )
    assert resp.status_code == 200, resp.text
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture()
def seeded_env(db_session: Session) -> dict:
    today = datetime.now(UTC).date()
    pwd = hash_password("Password123!")

    super_admin = User(
        username="superadmin",
        email="super@example.com",
        hashed_password=pwd,
        first_name="Super",
        last_name="Admin",
        role=UserRole.SUPER_ADMIN,
        is_active=True,
    )
    gym1 = Gym(name="Alpha Gym", address="101 Alpha Rd", contact_number="111-111-1111")
    gym2 = Gym(name="Beta Gym", address="202 Beta Ave", contact_number="222-222-2222")
    db_session.add_all([super_admin, gym1, gym2])
    db_session.flush()

    admin1_user = User(
        username="admin1",
        email="admin1@example.com",
        hashed_password=pwd,
        first_name="Admin",
        last_name="One",
        role=UserRole.GYM_ADMIN,
        is_active=True,
    )
    admin2_user = User(
        username="admin2",
        email="admin2@example.com",
        hashed_password=pwd,
        first_name="Admin",
        last_name="Two",
        role=UserRole.GYM_ADMIN,
        is_active=True,
    )
    db_session.add_all([admin1_user, admin2_user])
    db_session.flush()

    db_session.add_all(
        [
            GymAdmin(user_id=admin1_user.id, gym_id=gym1.id),
            GymAdmin(user_id=admin2_user.id, gym_id=gym2.id),
        ]
    )

    plan1 = MembershipPlan(
        gym_id=gym1.id,
        name="Alpha Monthly",
        price=Decimal("50.00"),
        duration_in_days=30,
        description="Monthly access",
    )
    plan2 = MembershipPlan(
        gym_id=gym2.id,
        name="Beta Monthly",
        price=Decimal("60.00"),
        duration_in_days=30,
        description="Beta access",
    )
    db_session.add_all([plan1, plan2])
    db_session.flush()

    member1_user = User(
        username="member1",
        email="member1@example.com",
        hashed_password=pwd,
        first_name="Member",
        last_name="One",
        phone="555-0001",
        address="10 Oak St",
        role=UserRole.MEMBER,
        is_active=True,
    )
    member2_user = User(
        username="member2",
        email="member2@example.com",
        hashed_password=pwd,
        first_name="Member",
        last_name="Two",
        phone="555-0002",
        address="20 Pine St",
        role=UserRole.MEMBER,
        is_active=True,
    )
    db_session.add_all([member1_user, member2_user])
    db_session.flush()

    member1 = Member(
        user_id=member1_user.id,
        gym_id=gym1.id,
        membership_plan_id=plan1.id,
        start_date=today - timedelta(days=5),
        end_date=today + timedelta(days=25),
        is_active=True,
    )
    member2 = Member(
        user_id=member2_user.id,
        gym_id=gym2.id,
        membership_plan_id=plan2.id,
        start_date=today - timedelta(days=5),
        end_date=today + timedelta(days=25),
        is_active=True,
    )
    db_session.add_all([member1, member2])
    db_session.flush()

    payment1 = Payment(
        member_id=member1.id,
        gym_id=gym1.id,
        amount=Decimal("50.00"),
        payment_date=today,
        payment_method=PaymentMethod.CASH,
        status=PaymentStatus.PAID,
    )
    payment2 = Payment(
        member_id=member2.id,
        gym_id=gym2.id,
        amount=Decimal("60.00"),
        payment_date=today,
        payment_method=PaymentMethod.BANK,
        status=PaymentStatus.PENDING,
    )
    locker1 = Locker(gym_id=gym1.id, locker_number="A-01", is_available=True)
    locker2 = Locker(gym_id=gym2.id, locker_number="B-01", is_available=True)
    db_session.add_all([payment1, payment2, locker1, locker2])
    db_session.commit()

    return {
        "password": "Password123!",
        "super_admin": super_admin,
        "gym1": gym1,
        "gym2": gym2,
        "admin1_user": admin1_user,
        "admin2_user": admin2_user,
        "plan1": plan1,
        "plan2": plan2,
        "member1": member1,
        "member2": member2,
        "payment1": payment1,
        "payment2": payment2,
        "locker1": locker1,
        "locker2": locker2,
    }
