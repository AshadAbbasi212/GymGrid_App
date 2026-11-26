from datetime import timedelta
from decimal import Decimal

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.rate_limit import limiter
from app.core.security import create_password_reset_token
from app.models.enums import PaymentMethod, PaymentStatus
from app.models.locker import Locker
from app.models.payment import Payment
from app.models.user import User
from app.services.serializers import today_utc
from tests.conftest import login_and_get_headers


def test_delete_member_removes_user_and_allows_reenrollment(
    client: TestClient, db_session: Session, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    plan1 = seeded_env["plan1"]
    locker1 = seeded_env["locker1"]

    payload = {
        "username": "reusable_athlete",
        "email": "reusable@example.com",
        "password": "Password123!",
        "first_name": "Reuse",
        "last_name": "Athlete",
        "membership_plan_id": plan1.id,
        "locker_id": locker1.id,
        "payment_status": "paid",
    }
    res1 = client.post("/api/v1/members", headers=admin1_headers, json=payload)
    assert res1.status_code == 201, res1.text
    member_id = res1.json()["id"]
    assert res1.json()["locker"]["id"] == locker1.id

    del_res = client.delete(f"/api/v1/members/{member_id}", headers=admin1_headers)
    assert del_res.status_code == 200
    assert db_session.scalar(select(User).where(User.email == "reusable@example.com")) is None

    # Re-creating the same email/username and reusing the released locker succeeds
    res2 = client.post("/api/v1/members", headers=admin1_headers, json=payload)
    assert res2.status_code == 201


def test_same_gym_plan_change_preserves_active_and_pending_filter(
    client: TestClient, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])

    # Create a second plan in gym1
    p2 = client.post(
        "/api/v1/plans",
        headers=admin1_headers,
        json={"name": "Gym1 Plus", "price": "75.00", "duration_in_days": 60},
    )
    assert p2.status_code == 201

    # Active unexpired member switching plan within same gym remains active
    switch = client.post(
        "/api/v1/member/me/change-plan",
        headers=member1_headers,
        json={
            "gym_id": seeded_env["gym1"].id,
            "membership_plan_id": p2.json()["id"],
            "payment_method": "cash",
        },
    )
    assert switch.status_code == 200
    assert switch.json()["is_active"] is True

    # Self-onboarded member awaiting payment appears under pending_activation filter
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "username": "pending_pat",
            "email": "pending.pat@example.com",
            "password": "Password123!",
            "first_name": "Pending",
            "last_name": "Pat",
        },
    )
    assert reg.status_code == 201
    pat_headers = {"Authorization": f"Bearer {reg.json()['access_token']}"}
    ob = client.post(
        "/api/v1/member/me/onboard",
        headers=pat_headers,
        json={
            "gym_id": seeded_env["gym1"].id,
            "membership_plan_id": seeded_env["plan1"].id,
            "phone": "555-0001",
            "address": "10 Pending St",
            "payment_method": "cash",
        },
    )
    assert ob.status_code == 201
    pending_list = client.get("/api/v1/members?status=pending_activation", headers=admin1_headers)
    assert pending_list.status_code == 200
    assert any(item["username"] == "pending_pat" for item in pending_list.json()["items"])


def test_historical_payment_edit_does_not_flip_member_active_state(
    client: TestClient, db_session: Session, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    member1 = seeded_env["member1"]
    today = today_utc()

    old_payment = Payment(
        member_id=member1.id,
        gym_id=member1.gym_id,
        amount=Decimal("50.00"),
        payment_date=today - timedelta(days=30),
        payment_method=PaymentMethod.CASH,
        status=PaymentStatus.PAID,
    )
    db_session.add(old_payment)
    db_session.commit()

    # Marking historical payment failed leaves active member untouched
    res = client.patch(
        f"/api/v1/payments/{old_payment.id}",
        headers=admin1_headers,
        json={"status": "failed"},
    )
    assert res.status_code == 200
    db_session.refresh(member1)
    assert member1.is_active is True


def test_provision_gym_request_currency_attendance_summary_and_audits(
    client: TestClient, seeded_env: dict
) -> None:
    req = client.post(
        "/api/v1/public/gym-requests",
        json={
            "name": "Karachi Barbell",
            "email": "kb@example.com",
            "phone": "555-4444",
            "message": "Want to onboard our club.",
        },
    )
    assert req.status_code == 201
    req_id = req.json()["id"]

    super_headers = login_and_get_headers(client, "superadmin", seeded_env["password"])
    prov = client.post(
        f"/api/v1/gym-requests/{req_id}/provision",
        headers=super_headers,
        json={
            "gym_name": "Karachi Barbell Club",
            "gym_address": "Clifton Block 5",
            "gym_contact_number": "555-4444",
            "currency": "pkr",
            "admin_username": "kb_admin",
            "admin_email": "kb@example.com",
            "admin_password": "Password123!",
            "admin_first_name": "Bilal",
            "admin_last_name": "Khan",
            "admin_phone": "555-4444",
        },
    )
    assert prov.status_code == 201, prov.text
    assert prov.json()["gym"]["currency"] == "PKR"
    assert prov.json()["request"]["status"] == "approved"

    # Re-provisioning an approved request returns 409
    assert (
        client.post(
            f"/api/v1/gym-requests/{req_id}/provision",
            headers=super_headers,
            json={
                "gym_name": "Duplicate",
                "gym_address": "Elsewhere",
                "gym_contact_number": "555-0000",
                "currency": "USD",
                "admin_username": "dup_kb",
                "admin_email": "dupkb@example.com",
                "admin_password": "Password123!",
                "admin_first_name": "Dup",
                "admin_last_name": "Admin",
            },
        ).status_code
        == 409
    )

    # Attendance summary & audit logs cover locker + check-in
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    ci = client.post(
        "/api/v1/attendance/check-in",
        headers=admin1_headers,
        json={"member_id": seeded_env["member1"].id},
    )
    assert ci.status_code == 201
    summary = client.get("/api/v1/attendance/summary", headers=admin1_headers)
    assert summary.status_code == 200
    assert summary.json()["total_visits"] == 1
    assert summary.json()["currently_checked_in"] == 1

    locker1: Locker = seeded_env["locker1"]
    assert (
        client.post(
            f"/api/v1/lockers/{locker1.id}/assign",
            headers=admin1_headers,
            json={"member_id": seeded_env["member1"].id},
        ).status_code
        == 200
    )

    audits = client.get("/api/v1/audit-logs", headers=admin1_headers).json()["items"]
    entity_types = {a["entity_type"] for a in audits}
    assert "attendance" in entity_types
    assert "locker" in entity_types


def test_forgot_and_reset_password_and_rate_limiter(
    client: TestClient, db_session: Session, seeded_env: dict
) -> None:
    user = db_session.scalar(select(User).where(User.username == "member1"))
    assert user is not None

    forgot = client.post(
        "/api/v1/auth/forgot-password",
        json={"email": "unknown-nonexistent@example.com"},
    )
    assert forgot.status_code == 200

    token = create_password_reset_token(user.id, user.token_version)
    reset = client.post(
        "/api/v1/auth/reset-password",
        json={"token": token, "new_password": "BrandNewPassword123!"},
    )
    assert reset.status_code == 200

    # Token is single-use because token_version incremented
    replay = client.post(
        "/api/v1/auth/reset-password",
        json={"token": token, "new_password": "AnotherPassword123!"},
    )
    assert replay.status_code == 400

    # New password authenticates cleanly
    headers = login_and_get_headers(client, "member1", "BrandNewPassword123!")
    assert client.get("/api/v1/auth/me", headers=headers).status_code == 200

    # Direct sliding-window limiter check
    limiter.clear()
    limiter.check("unit_test", "127.0.0.1", max_requests=2, window_seconds=60)
    limiter.check("unit_test", "127.0.0.1", max_requests=2, window_seconds=60)
    try:
        limiter.check("unit_test", "127.0.0.1", max_requests=2, window_seconds=60)
        raise AssertionError("Expected rate limit exception on 3rd hit")
    except Exception as exc:
        assert getattr(exc, "status_code", None) == 429
    limiter.clear()


def test_in_app_notifications_for_both_member_and_admin_and_checkin_warnings(
    client: TestClient, db_session: Session, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    member1 = seeded_env["member1"]
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])

    # Set member1 to expire in 3 days so check-in emits reception warning + logs reminder
    member1.end_date = today_utc() + timedelta(days=3)
    db_session.add(member1)
    db_session.commit()

    ci = client.post(
        "/api/v1/attendance/check-in",
        headers=admin1_headers,
        json={"member_id": member1.id},
    )
    assert ci.status_code == 201
    warnings = ci.json()["warnings"]
    assert any("expires in 3 day(s)" in w for w in warnings)

    # Both member and gym admin receive the unread notification independently
    m_notifs = client.get("/api/v1/member/me/notifications", headers=member1_headers)
    assert m_notifs.status_code == 200
    assert m_notifs.json()["unread_count"] == 1

    a_notifs = client.get("/api/v1/reminders/notifications", headers=admin1_headers)
    assert a_notifs.status_code == 200
    assert a_notifs.json()["unread_count"] == 1

    # Member marking notification read leaves admin's unread state intact
    notif_id = m_notifs.json()["items"][0]["id"]
    assert (
        client.post(
            "/api/v1/member/me/notifications/read",
            headers=member1_headers,
            json={"notification_id": notif_id},
        ).status_code
        == 200
    )
    assert (
        client.get("/api/v1/member/me/notifications", headers=member1_headers).json()[
            "unread_count"
        ]
        == 0
    )
    assert (
        client.get("/api/v1/reminders/notifications", headers=admin1_headers).json()[
            "unread_count"
        ]
        == 1
    )

    # Admin marking all read clears admin unread counter
    assert (
        client.post("/api/v1/reminders/notifications/read", headers=admin1_headers).status_code
        == 200
    )
    assert (
        client.get("/api/v1/reminders/notifications", headers=admin1_headers).json()[
            "unread_count"
        ]
        == 0
    )

