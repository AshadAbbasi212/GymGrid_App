from datetime import UTC, datetime, timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.user import User

pytestmark = pytest.mark.skip(reason="Forgot password temporarily disabled")


def test_forgot_and_reset_password_with_5_digit_otp(
    client: TestClient, db_session: Session, seeded_env: dict, monkeypatch
) -> None:
    sent_emails: list[dict[str, str]] = []

    class FakeEmailBackend:
        def send_email(self, *, to: str, subject: str, body: str) -> None:
            sent_emails.append({"to": to, "subject": subject, "body": body})

    monkeypatch.setattr("app.api.v1.auth.get_email_backend", lambda: FakeEmailBackend())
    monkeypatch.setattr(settings, "ENVIRONMENT", "production")
    monkeypatch.setattr(settings, "EMAIL_BACKEND", "brevo")

    res = client.post("/api/v1/auth/forgot-password", json={"email": "member1@example.com"})
    assert res.status_code == 200
    body = res.json()
    assert body["reset_token"] is None
    assert len(sent_emails) == 1

    # Extract 5-digit numeric code from email body
    lines = [line.strip() for line in sent_emails[0]["body"].splitlines() if line.strip().isdigit()]
    assert len(lines) == 1
    otp_code = lines[0]
    assert len(otp_code) == 5

    # Wrong code fails
    bad = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "member1@example.com",
            "token": "00000" if otp_code != "00000" else "99999",
            "new_password": "NewStrongPass123!",
        },
    )
    assert bad.status_code == 400

    # Correct 5-digit code resets password
    ok = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "member1@example.com",
            "token": otp_code,
            "new_password": "NewStrongPass123!",
        },
    )
    assert ok.status_code == 200

    # Reusing the same code fails
    reuse = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "member1@example.com",
            "token": otp_code,
            "new_password": "AnotherPass123!",
        },
    )
    assert reuse.status_code == 400

    # User can log in with the new password
    login = client.post(
        "/api/v1/auth/login",
        json={"username": "member1", "password": "NewStrongPass123!"},
    )
    assert login.status_code == 200


def test_otp_lockout_and_expiry(
    client: TestClient, db_session: Session, seeded_env: dict, monkeypatch
) -> None:
    monkeypatch.setattr(settings, "ENVIRONMENT", "development")
    monkeypatch.setattr(settings, "EMAIL_BACKEND", "console")

    res = client.post("/api/v1/auth/forgot-password", json={"email": "member1@example.com"})
    assert res.status_code == 200
    otp_code = res.json()["reset_token"]
    assert len(otp_code) == 5 and otp_code.isdigit()

    wrong_code = "00000" if otp_code != "00000" else "99999"
    for _ in range(5):
        r = client.post(
            "/api/v1/auth/reset-password",
            json={
                "email": "member1@example.com",
                "token": wrong_code,
                "new_password": "NewStrongPass123!",
            },
        )
        assert r.status_code == 400

    # Even the real code is invalidated after 5 failed attempts
    after_lockout = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "member1@example.com",
            "token": otp_code,
            "new_password": "NewStrongPass123!",
        },
    )
    assert after_lockout.status_code == 400

    # Expired OTP fails
    res2 = client.post("/api/v1/auth/forgot-password", json={"email": "member1@example.com"})
    otp2 = res2.json()["reset_token"]
    user = db_session.scalar(select(User).where(User.email == "member1@example.com"))
    assert user is not None
    user.reset_otp_expires_at = datetime.now(UTC) - timedelta(minutes=1)
    db_session.add(user)
    db_session.commit()

    expired = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "member1@example.com",
            "token": otp2,
            "new_password": "NewStrongPass123!",
        },
    )
    assert expired.status_code == 400
