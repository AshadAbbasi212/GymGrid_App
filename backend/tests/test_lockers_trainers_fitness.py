from datetime import timedelta
from decimal import Decimal

from fastapi.testclient import TestClient

from app.services.serializers import today_utc
from tests.conftest import login_and_get_headers


def test_bulk_locker_creation_and_duplicate_skip(client: TestClient, seeded_env: dict) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])

    # Pre-create B-02 so bulk run skips it cleanly
    pre = client.post(
        "/api/v1/lockers",
        headers=admin1_headers,
        json={"locker_number": "B-02"},
    )
    assert pre.status_code == 201

    bulk_res = client.post(
        "/api/v1/lockers/bulk",
        headers=admin1_headers,
        json={"count": 33, "prefix": "B-", "start_number": 1, "zero_pad": 2},
    )
    assert bulk_res.status_code == 201, bulk_res.text
    data = bulk_res.json()
    assert data["created_count"] == 32
    assert data["skipped_count"] == 1
    assert data["first_locker_number"] == "B-01"
    assert data["last_locker_number"] == "B-33"


def test_trainers_portal_booking_conflicts_notifications_and_assignment(
    client: TestClient, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    admin2_headers = login_and_get_headers(client, "admin2", seeded_env["password"])
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])
    member2_headers = login_and_get_headers(client, "member2", seeded_env["password"])

    # Admin1 adds a gym trainer
    tr_res = client.post(
        "/api/v1/trainers",
        headers=admin1_headers,
        json={
            "username": "trainer_sam",
            "email": "sam.trainer@example.com",
            "password": "Password123!",
            "first_name": "Sam",
            "last_name": "Coach",
            "specialty": "Olympic Lifting",
            "hourly_rate": "50.00",
            "experience_years": 6,
            "seed_default_availability": False,
        },
    )
    assert tr_res.status_code == 201, tr_res.text
    trainer_id = tr_res.json()["id"]

    # Cross-gym admin2 cannot delete gym1's trainer or assign to gym1 member
    forbidden_del = client.delete(f"/api/v1/trainers/{trainer_id}", headers=admin2_headers)
    assert forbidden_del.status_code == 403

    # Admin1 assigns Sam Coach to member1
    member1 = seeded_env["member1"]
    assign_res = client.post(
        f"/api/v1/members/{member1.id}/assign-trainer",
        headers=admin1_headers,
        json={"trainer_id": trainer_id},
    )
    assert assign_res.status_code == 200, assign_res.text
    assert assign_res.json()["assigned_trainer_id"] == trainer_id
    assert assign_res.json()["assigned_trainer_name"] == "Sam Coach"

    # Trainer logs into /trainer workspace & adds availability for tomorrow's weekday
    trainer_headers = login_and_get_headers(client, "trainer_sam", "Password123!")
    target_date = today_utc() + timedelta(days=1)
    slot_res = client.post(
        f"/api/v1/trainers/{trainer_id}/availability",
        headers=trainer_headers,
        json={
            "day_of_week": target_date.weekday(),
            "start_time": "09:00",
            "end_time": "14:00",
            "is_active": True,
        },
    )
    assert slot_res.status_code == 201, slot_res.text

    # Member2 (gym2) cannot book gym1's trainer
    cross_book = client.post(
        "/api/v1/trainers/bookings",
        headers=member2_headers,
        json={
            "trainer_id": trainer_id,
            "session_date": target_date.isoformat(),
            "start_time": "10:00",
            "duration_minutes": 60,
        },
    )
    assert cross_book.status_code == 403

    # Booking outside availability window is blocked
    outside = client.post(
        "/api/v1/trainers/bookings",
        headers=member1_headers,
        json={
            "trainer_id": trainer_id,
            "session_date": target_date.isoformat(),
            "start_time": "18:00",
            "duration_minutes": 60,
        },
    )
    assert outside.status_code == 409

    # Valid booking inside slot succeeds
    book_res = client.post(
        "/api/v1/trainers/bookings",
        headers=member1_headers,
        json={
            "trainer_id": trainer_id,
            "session_date": target_date.isoformat(),
            "start_time": "10:00",
            "duration_minutes": 60,
            "goal_notes": "Clean & Jerk form",
        },
    )
    assert book_res.status_code == 201, book_res.text
    booking_id = book_res.json()["id"]

    # Double-booking same date & time slot is blocked
    dup_book = client.post(
        "/api/v1/trainers/bookings",
        headers=member1_headers,
        json={
            "trainer_id": trainer_id,
            "session_date": target_date.isoformat(),
            "start_time": "10:00",
            "duration_minutes": 60,
        },
    )
    assert dup_book.status_code == 409

    # Trainer receives notification alert for new booking
    tr_notifs = client.get("/api/v1/trainers/me/notifications", headers=trainer_headers).json()
    assert tr_notifs["unread_count"] >= 1

    # Trainer confirms booking -> Member receives notification alert
    conf_res = client.patch(
        f"/api/v1/trainers/bookings/{booking_id}",
        headers=trainer_headers,
        json={"status": "confirmed", "trainer_notes": "See you at platform 2"},
    )
    assert conf_res.status_code == 200
    assert conf_res.json()["status"] == "confirmed"

    m_notifs = client.get("/api/v1/member/me/notifications", headers=member1_headers).json()
    assert any(item["reminder_type"] == "booking_update" for item in m_notifs["items"])


def test_member_body_profile_ai_recommendations_and_workout_log(
    client: TestClient, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])

    # Upsert height & weight -> BMI computed cleanly
    prof_res = client.put(
        "/api/v1/fitness/profile",
        headers=member1_headers,
        json={
            "weight_kg": "80.0",
            "height_cm": "180.0",
            "age": 28,
            "fitness_goal": "muscle_gain",
            "experience_level": "intermediate",
            "workout_days_per_week": 4,
            "injuries_or_notes": "Mild lower back tightness",
        },
    )
    assert prof_res.status_code == 200, prof_res.text
    prof = prof_res.json()
    assert Decimal(prof["bmi"]) == Decimal("24.7")
    assert prof["bmi_category"] == "Normal Weight"

    # Log Leg Day today
    log_res = client.post(
        "/api/v1/fitness/workouts",
        headers=member1_headers,
        json={
            "workout_type": "Leg Day",
            "muscle_groups": "Quads, Hamstrings, Calves",
            "exercises_summary": "Back Squat 4x8, RDL 3x10",
            "duration_minutes": 55,
            "calories_burned": 420,
        },
    )
    assert log_res.status_code == 201, log_res.text
    log_id = log_res.json()["id"]

    # AI recommendation engine skips Leg Day for balanced next session
    rec_res = client.get("/api/v1/fitness/recommendations", headers=member1_headers)
    assert rec_res.status_code == 200
    rec = rec_res.json()
    assert rec["todays_focus"]["workout_type"] != "Leg Day"
    assert rec["daily_calorie_target"] > 1500
    assert len(rec["weekly_plan"]) >= 3

    # Streak & stats reflect logged session
    dash = client.get("/api/v1/fitness/profile", headers=member1_headers).json()
    assert dash["stats"]["total_workouts"] >= 1
    assert dash["stats"]["current_streak_days"] >= 1
    assert dash["stats"]["muscle_counts"].get("Leg Day", 0) >= 1

    # Trainer/Admin can inspect assigned member's progress
    member1 = seeded_env["member1"]
    prog = client.get(f"/api/v1/trainers/members/{member1.id}/progress", headers=admin1_headers)
    assert prog.status_code == 200
    assert prog.json()["body_profile"]["bmi_category"] == "Normal Weight"
    assert len(prog.json()["recent_workouts"]) >= 1

    # Member can delete own workout log
    del_res = client.delete(f"/api/v1/fitness/workouts/{log_id}", headers=member1_headers)
    assert del_res.status_code == 200
