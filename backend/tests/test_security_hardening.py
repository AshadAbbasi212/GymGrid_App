import pytest
from fastapi.testclient import TestClient
from sqlalchemy.orm import Session

from app.core.config import Settings, settings
from app.core.rate_limit import limiter
from app.core.security import decode_token, hash_password
from app.main import create_app
from app.models.enums import UserRole
from app.models.membership import Member, MembershipPlan
from app.models.user import User
from tests.conftest import login_and_get_headers


def test_password_strength_enforced_across_endpoints(client: TestClient, seeded_env: dict) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    weak_passwords = ["12345678", "alllowercase1", "ALLUPPERCASE1", "NoNumbersHere!", "Short1!"]

    for weak in weak_passwords:
        reg = client.post(
            "/api/v1/auth/register",
            json={
                "username": "weaktest1",
                "email": "weaktest1@example.com",
                "password": weak,
                "first_name": "Weak",
                "last_name": "Pass",
            },
        )
        assert reg.status_code == 422, f"Accepted weak registration password {weak!r}"

        tr = client.post(
            "/api/v1/trainers",
            headers=admin1_headers,
            json={
                "username": "weaktrainer1",
                "email": "weaktrainer1@example.com",
                "password": weak,
                "first_name": "Weak",
                "last_name": "Trainer",
                "specialty": "Cardio",
            },
        )
        assert tr.status_code == 422, f"Accepted weak trainer password {weak!r}"


def test_case_insensitive_username_uniqueness(client: TestClient, seeded_env: dict) -> None:
    dup = client.post(
        "/api/v1/auth/register",
        json={
            "username": "SUPERADMIN",
            "email": "spoof@example.com",
            "password": "StrongPassword123!",
            "first_name": "Look",
            "last_name": "Alike",
        },
    )
    assert dup.status_code == 409


def test_token_type_confusion_and_trainer_deactivation_revocation(
    client: TestClient, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    tr_res = client.post(
        "/api/v1/trainers",
        headers=admin1_headers,
        json={
            "username": "sec_trainer",
            "email": "sec.trainer@example.com",
            "password": "StrongPassword123!",
            "first_name": "Sec",
            "last_name": "Trainer",
            "specialty": "Mobility",
        },
    )
    assert tr_res.status_code == 201
    trainer_id = tr_res.json()["id"]

    login_res = client.post(
        "/api/v1/auth/login",
        json={"username": "sec_trainer", "password": "StrongPassword123!"},
    )
    assert login_res.status_code == 200
    tokens = login_res.json()

    # Refresh token includes signed role and cannot be used as access token
    decoded_refresh = decode_token(tokens["refresh_token"], expected_type="refresh")
    assert decoded_refresh["role"] == "trainer"
    assert (
        client.get(
            "/api/v1/auth/me",
            headers={"Authorization": f"Bearer {tokens['refresh_token']}"},
        ).status_code
        == 401
    )
    assert (
        client.post(
            "/api/v1/auth/refresh",
            json={"refresh_token": tokens["access_token"]},
        ).status_code
        == 401
    )

    # Deactivating trainer revokes existing access & refresh tokens immediately
    deact = client.patch(
        f"/api/v1/trainers/{trainer_id}",
        headers=admin1_headers,
        json={"is_active": False},
    )
    assert deact.status_code == 200
    assert (
        client.get(
            "/api/v1/auth/me",
            headers={"Authorization": f"Bearer {tokens['access_token']}"},
        ).status_code
        == 401
    )
    assert (
        client.post(
            "/api/v1/auth/refresh",
            json={"refresh_token": tokens["refresh_token"]},
        ).status_code
        == 401
    )


def test_trainer_least_privilege_member_health_progress(
    client: TestClient, seeded_env: dict, db_session: Session
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    member1 = seeded_env["member1"]

    # Second member in same gym1 NOT assigned or booked with trainer
    other_user = User(
        username="unassigned_m1",
        email="unassigned@example.com",
        hashed_password=hash_password("Password123!"),
        first_name="Unassigned",
        last_name="Member",
        role=UserRole.MEMBER,
        is_active=True,
    )
    db_session.add(other_user)
    db_session.flush()
    other_member = Member(
        user_id=other_user.id,
        gym_id=seeded_env["gym1"].id,
        is_active=True,
    )
    db_session.add(other_member)
    db_session.commit()

    tr_res = client.post(
        "/api/v1/trainers",
        headers=admin1_headers,
        json={
            "username": "priv_trainer",
            "email": "priv.trainer@example.com",
            "password": "StrongPassword123!",
            "first_name": "Priv",
            "last_name": "Coach",
            "specialty": "Rehab",
        },
    )
    assert tr_res.status_code == 201
    trainer_id = tr_res.json()["id"]
    tr_headers = login_and_get_headers(client, "priv_trainer", "StrongPassword123!")

    # Cannot inspect unrelated member in same gym
    assert (
        client.get(
            f"/api/v1/trainers/members/{other_member.id}/progress", headers=tr_headers
        ).status_code
        == 403
    )

    # Once assigned to member1, inspection succeeds
    assert (
        client.post(
            f"/api/v1/members/{member1.id}/assign-trainer",
            headers=admin1_headers,
            json={"trainer_id": trainer_id},
        ).status_code
        == 200
    )
    assert (
        client.get(
            f"/api/v1/trainers/members/{member1.id}/progress", headers=tr_headers
        ).status_code
        == 200
    )


def test_inactive_plans_hidden_from_members(
    client: TestClient, seeded_env: dict, db_session: Session
) -> None:
    member_headers = login_and_get_headers(client, "member1", seeded_env["password"])
    secret_plan = MembershipPlan(
        gym_id=seeded_env["gym1"].id,
        name="Hidden VIP Legacy Plan",
        price="999.00",
        duration_in_days=30,
        is_active=False,
    )
    db_session.add(secret_plan)
    db_session.commit()

    # Passing is_active=false must not reveal inactive plans to members
    res = client.get("/api/v1/plans?is_active=false", headers=member_headers)
    assert res.status_code == 200
    names = [p["name"] for p in res.json()["items"]]
    assert "Hidden VIP Legacy Plan" not in names


def test_csv_formula_injection_neutralized(
    client: TestClient, seeded_env: dict, db_session: Session
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])

    # Create member with formula-like name and leading '+' phone
    res_m = client.post(
        "/api/v1/members",
        headers=admin1_headers,
        json={
            "username": "csv_attacker",
            "email": "csv.attacker@example.com",
            "password": "Password123!",
            "first_name": "=CMD('calc')",
            "last_name": "Test",
            "phone": "+1-555-9999",
            "membership_plan_id": seeded_env["plan1"].id,
        },
    )
    assert res_m.status_code == 201, res_m.text

    res_exp = client.post(
        "/api/v1/reports/expenses",
        headers=admin1_headers,
        json={"title": "@SUM(1+1)", "category": "other", "amount": "12.00"},
    )
    assert res_exp.status_code == 201

    members_csv = client.get("/api/v1/reports/export/members.csv", headers=admin1_headers)
    assert members_csv.status_code == 200
    assert "'=CMD('calc') Test" in members_csv.text
    assert "'+1-555-9999" in members_csv.text

    expenses_csv = client.get("/api/v1/reports/export/expenses.csv", headers=admin1_headers)
    assert expenses_csv.status_code == 200
    assert "'@SUM(1+1)" in expenses_csv.text


def test_rate_limit_ignores_spoofed_forwarded_ip_and_locks_account(
    client: TestClient, seeded_env: dict
) -> None:
    prev_env = settings.ENVIRONMENT
    prev_rl = settings.RATE_LIMIT_ENABLED
    prev_trust = settings.TRUST_PROXY_HEADERS
    limiter.clear()
    settings.ENVIRONMENT = "development"
    settings.RATE_LIMIT_ENABLED = True
    settings.TRUST_PROXY_HEADERS = False
    try:
        # Spoofing X-Forwarded-For must NOT bypass account failed-login lockout (10 fails / 5 min)
        statuses = []
        for idx in range(11):
            r = client.post(
                "/api/v1/auth/login",
                headers={"X-Forwarded-For": f"10.10.0.{idx + 1}"},
                json={"username": "member1", "password": "WrongPassword999!"},
            )
            statuses.append(r.status_code)
        assert 429 in statuses
    finally:
        settings.ENVIRONMENT = prev_env
        settings.RATE_LIMIT_ENABLED = prev_rl
        settings.TRUST_PROXY_HEADERS = prev_trust
        limiter.clear()


def test_security_headers_and_production_docs_disabled(client: TestClient) -> None:
    res = client.get("/api/v1/health")
    assert res.status_code == 200
    assert res.headers.get("x-content-type-options") == "nosniff"
    assert res.headers.get("x-frame-options") == "DENY"
    assert res.headers.get("referrer-policy") == "strict-origin-when-cross-origin"
    assert "no-store" in (res.headers.get("cache-control") or "")

    prev_debug = settings.DEBUG
    prev_env = settings.ENVIRONMENT
    prev_secret = settings.JWT_SECRET_KEY
    try:
        settings.DEBUG = False
        settings.ENVIRONMENT = "production"
        settings.JWT_SECRET_KEY = "a" * 64
        prod_app = create_app()
        assert prod_app.docs_url is None
        assert prod_app.redoc_url is None
        assert prod_app.openapi_url is None
    finally:
        settings.DEBUG = prev_debug
        settings.ENVIRONMENT = prev_env
        settings.JWT_SECRET_KEY = prev_secret

    with pytest.raises(ValueError):
        Settings(ENVIRONMENT="production", JWT_SECRET_KEY="change-this-in-prod")
