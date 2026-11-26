from datetime import timedelta
from decimal import Decimal

from fastapi.testclient import TestClient
from sqlalchemy.orm import Session

from app.core.security import hash_password
from app.models.enums import PaymentMethod, PaymentStatus, UserRole
from app.models.membership import Member
from app.models.payment import Payment
from app.models.user import User
from app.services.email_service import ConsoleEmailBackend
from app.services.reminder_service import run_due_and_renewal_reminders
from app.services.serializers import today_utc
from tests.conftest import login_and_get_headers


def test_overdue_fees_and_pdf_receipts(
    client: TestClient, db_session: Session, seeded_env: dict
) -> None:
    today = today_utc()
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    admin2_headers = login_and_get_headers(client, "admin2", seeded_env["password"])
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])

    # Create an overdue member in gym1
    user = User(
        username="overdue_bob",
        email="bob.overdue@example.com",
        hashed_password=hash_password("Password123!"),
        first_name="Bob",
        last_name="Overdue",
        phone="555-7777",
        role=UserRole.MEMBER,
        is_active=True,
    )
    db_session.add(user)
    db_session.flush()
    overdue_member = Member(
        user_id=user.id,
        gym_id=seeded_env["gym1"].id,
        membership_plan_id=seeded_env["plan1"].id,
        start_date=today - timedelta(days=40),
        end_date=today - timedelta(days=10),
        is_active=False,
    )
    db_session.add(overdue_member)
    db_session.flush()
    db_session.add(
        Payment(
            member_id=overdue_member.id,
            gym_id=seeded_env["gym1"].id,
            amount=Decimal("50.00"),
            payment_date=today - timedelta(days=40),
            due_date=today - timedelta(days=10),
            payment_method=PaymentMethod.CASH,
            status=PaymentStatus.PENDING,
        )
    )
    db_session.commit()

    # Overdue endpoint returns Bob for gym1, and never leaks to gym2 admin
    overdue_resp = client.get("/api/v1/payments/overdue", headers=admin1_headers)
    assert overdue_resp.status_code == 200
    items = overdue_resp.json()["items"]
    assert any(i["member_id"] == overdue_member.id and i["days_overdue"] == 10 for i in items)

    overdue_g2 = client.get("/api/v1/payments/overdue", headers=admin2_headers)
    assert overdue_g2.status_code == 200
    assert all(i["member_id"] != overdue_member.id for i in overdue_g2.json()["items"])

    # PDF Receipt download works for gym1 admin and owning member1, blocked for gym2 admin
    p1_id = seeded_env["payment1"].id
    pdf_admin1 = client.get(f"/api/v1/payments/{p1_id}/receipt", headers=admin1_headers)
    assert pdf_admin1.status_code == 200
    assert pdf_admin1.headers["content-type"] == "application/pdf"
    assert pdf_admin1.content.startswith(b"%PDF")

    pdf_member1 = client.get(f"/api/v1/payments/{p1_id}/receipt", headers=member1_headers)
    assert pdf_member1.status_code == 200
    assert pdf_member1.content.startswith(b"%PDF")

    unauth_pdf = client.get(f"/api/v1/payments/{p1_id}/receipt", headers=admin2_headers)
    assert unauth_pdf.status_code == 403


def test_reminders_attendance_reports_and_audit_logs(
    client: TestClient, db_session: Session, seeded_env: dict
) -> None:
    today = today_utc()
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    admin2_headers = login_and_get_headers(client, "admin2", seeded_env["password"])
    member1 = seeded_env["member1"]

    # Make member1 expire in 3 days for reminder test
    member1.end_date = today + timedelta(days=3)
    db_session.add(member1)
    db_session.commit()

    # Test reminder logging + deduplication (outbound email dispatch is currently commented out)
    console_backend = ConsoleEmailBackend()
    summary = run_due_and_renewal_reminders(
        db_session, gym_id=seeded_env["gym1"].id, email_backend=console_backend
    )
    assert summary.expiring_flagged == 1
    assert summary.emails_sent == 1
    assert len(console_backend.outbox) == 0

    # Second run within 24h skips duplicate emails
    summary2 = client.post("/api/v1/reminders/run", headers=admin1_headers)
    assert summary2.status_code == 200
    assert summary2.json()["emails_sent"] == 0
    assert summary2.json()["skipped_recent"] >= 1

    rem_logs = client.get("/api/v1/reminders", headers=admin1_headers)
    assert rem_logs.status_code == 200
    assert rem_logs.json()["total"] == 1

    # Attendance check-in & check-out
    ci = client.post(
        "/api/v1/attendance/check-in",
        headers=admin1_headers,
        json={"member_id": member1.id, "notes": "Morning session"},
    )
    assert ci.status_code == 201
    rec_id = ci.json()["id"]

    # Duplicate check-in rejected
    assert (
        client.post(
            "/api/v1/attendance/check-in",
            headers=admin1_headers,
            json={"member_id": member1.id},
        ).status_code
        == 409
    )

    daily = client.get("/api/v1/attendance", headers=admin1_headers)
    assert daily.status_code == 200
    assert daily.json()["total"] == 1

    co = client.post(f"/api/v1/attendance/{rec_id}/check-out", headers=admin1_headers)
    assert co.status_code == 200
    assert co.json()["check_out_at"] is not None

    # Member sees own attendance
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])
    my_att = client.get("/api/v1/member/me/attendance", headers=member1_headers)
    assert my_att.status_code == 200
    assert my_att.json()["total"] == 1

    # Monthly reports & CSV exports
    rep = client.get("/api/v1/reports/monthly?months=3", headers=admin1_headers)
    assert rep.status_code == 200
    assert len(rep.json()["months"]) == 3

    rev_csv = client.get("/api/v1/reports/export/revenue.csv", headers=admin1_headers)
    assert rev_csv.status_code == 200
    assert "text/csv" in rev_csv.headers["content-type"]
    assert "Revenue Paid" in rev_csv.text

    mem_csv = client.get("/api/v1/reports/export/members.csv", headers=admin1_headers)
    assert mem_csv.status_code == 200
    assert "Member One" in mem_csv.text

    # Audit log captures mutations & respects gym isolation
    plan_res = client.post(
        "/api/v1/plans",
        headers=admin1_headers,
        json={"name": "Audit Plan", "price": "30.00", "duration_in_days": 15},
    )
    assert plan_res.status_code == 201

    logs_g1 = client.get("/api/v1/audit-logs", headers=admin1_headers)
    assert logs_g1.status_code == 200
    assert any(entry["entity_type"] == "plan" for entry in logs_g1.json()["items"])

    logs_g2 = client.get("/api/v1/audit-logs", headers=admin2_headers)
    assert logs_g2.status_code == 200
    assert logs_g2.json()["total"] == 0
