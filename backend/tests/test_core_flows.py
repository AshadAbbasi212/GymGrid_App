from datetime import date

from fastapi.testclient import TestClient

from tests.conftest import login_and_get_headers


def test_end_to_end_admin_and_member_flows(client: TestClient, seeded_env: dict) -> None:
    super_headers = login_and_get_headers(client, "superadmin", seeded_env["password"])

    # 1. Super admin creates a new gym + gym admin
    gym_resp = client.post(
        "/api/v1/gyms",
        headers=super_headers,
        json={"name": "Peak Athletics", "address": "500 Peak Blvd", "contact_number": "555-9000"},
    )
    assert gym_resp.status_code == 201
    gym_id = gym_resp.json()["id"]

    admin_resp = client.post(
        "/api/v1/gym-admins",
        headers=super_headers,
        json={
            "username": "peak_admin",
            "email": "peak@example.com",
            "password": "PeakPassword123!",
            "first_name": "Jordan",
            "last_name": "Vance",
            "gym_id": gym_id,
        },
    )
    assert admin_resp.status_code == 201
    peak_headers = login_and_get_headers(client, "peak_admin", "PeakPassword123!")

    # 2. Gym admin creates a plan & locker
    plan_resp = client.post(
        "/api/v1/plans",
        headers=peak_headers,
        json={
            "name": "Pro 60",
            "price": "89.50",
            "duration_in_days": 60,
            "description": "Two month membership",
        },
    )
    assert plan_resp.status_code == 201
    plan_id = plan_resp.json()["id"]

    locker_resp = client.post(
        "/api/v1/lockers",
        headers=peak_headers,
        json={"locker_number": "PK-10"},
    )
    assert locker_resp.status_code == 201
    locker_id = locker_resp.json()["id"]

    # 3. Member registers via public auth & onboards onto Peak Athletics
    reg_resp = client.post(
        "/api/v1/auth/register",
        json={
            "username": "sam_peak",
            "email": "sam.peak@example.com",
            "password": "SamPassword123!",
            "first_name": "Sam",
            "last_name": "Taylor",
        },
    )
    assert reg_resp.status_code == 201
    sam_headers = {"Authorization": f"Bearer {reg_resp.json()['access_token']}"}

    # Cross-gym plan selection is rejected!
    bad_onboard = client.post(
        "/api/v1/member/me/onboard",
        headers=sam_headers,
        json={
            "gym_id": gym_id,
            "membership_plan_id": seeded_env["plan1"].id,
            "phone": "555-7777",
            "address": "44 Maple Ave",
        },
    )
    assert bad_onboard.status_code == 400

    onboard_resp = client.post(
        "/api/v1/member/me/onboard",
        headers=sam_headers,
        json={
            "gym_id": gym_id,
            "membership_plan_id": plan_id,
            "phone": "555-7777",
            "address": "44 Maple Ave",
            "payment_method": "bank",
        },
    )
    assert onboard_resp.status_code == 201
    sam_member = onboard_resp.json()
    sam_member_id = sam_member["id"]
    assert sam_member["is_active"] is False
    assert len(sam_member["payments"]) == 1
    pending_payment_id = sam_member["payments"][0]["id"]

    # Duplicate onboard prevented cleanly
    assert (
        client.post(
            "/api/v1/member/me/onboard",
            headers=sam_headers,
            json={
                "gym_id": gym_id,
                "membership_plan_id": plan_id,
                "phone": "555-7777",
                "address": "44 Maple Ave",
            },
        ).status_code
        == 409
    )

    # 4. Gym admin marks payment paid -> activates member, assigns locker
    pay_update = client.patch(
        f"/api/v1/payments/{pending_payment_id}",
        headers=peak_headers,
        json={"status": "paid"},
    )
    assert pay_update.status_code == 200
    assert pay_update.json()["status"] == "paid"

    assign_locker_resp = client.post(
        f"/api/v1/lockers/{locker_id}/assign",
        headers=peak_headers,
        json={"member_id": sam_member_id},
    )
    assert assign_locker_resp.status_code == 200
    assert assign_locker_resp.json()["is_available"] is False

    # 5. Member self-service verifies active status, payment, and locker
    me_portal = client.get("/api/v1/member/me", headers=sam_headers)
    assert me_portal.status_code == 200
    portal_data = me_portal.json()["member"]
    assert portal_data["is_active"] is True
    assert portal_data["locker"]["locker_number"] == "PK-10"

    # 6. Admin can assign plan with explicit start/end dates & check dashboard stats
    assign_plan_resp = client.post(
        f"/api/v1/members/{sam_member_id}/assign-plan",
        headers=peak_headers,
        json={
            "membership_plan_id": plan_id,
            "start_date": date.today().isoformat(),
            "create_payment": True,
            "payment_method": "cash",
            "payment_status": "paid",
        },
    )
    assert assign_plan_resp.status_code == 200
    assert len(assign_plan_resp.json()["payments"]) == 2

    stats_resp = client.get("/api/v1/dashboard/stats", headers=peak_headers)
    assert stats_resp.status_code == 200
    assert stats_resp.json()["active_members"] == 1
    assert stats_resp.json()["occupied_lockers"] == 1

    # 7. Member changing gym automatically unassigns locker
    switch_resp = client.post(
        "/api/v1/member/me/change-plan",
        headers=sam_headers,
        json={
            "gym_id": seeded_env["gym1"].id,
            "membership_plan_id": seeded_env["plan1"].id,
            "payment_method": "cash",
        },
    )
    assert switch_resp.status_code == 200
    assert switch_resp.json()["gym_id"] == seeded_env["gym1"].id
    assert switch_resp.json()["locker"] is None

    # Locker PK-10 is now available again
    lockers_after = client.get("/api/v1/lockers", headers=peak_headers).json()["items"]
    assert lockers_after[0]["is_available"] is True
