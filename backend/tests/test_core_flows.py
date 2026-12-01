from datetime import date

from fastapi.testclient import TestClient

from tests.conftest import login_and_get_headers


def test_end_to_end_admin_and_member_flows(client: TestClient, seeded_env: dict) -> None:
    # 1. Admin signs up and directly creates their own gym
    reg_resp = client.post(
        "/api/v1/auth/register",
        json={
            "username": "peak_admin",
            "email": "peak@example.com",
            "password": "PeakPassword123!",
            "first_name": "Jordan",
            "last_name": "Vance",
        },
    )
    assert reg_resp.status_code == 201
    assert reg_resp.json()["user"]["role"] == "gym_admin"
    assert reg_resp.json()["user"]["gym_id"] is None
    peak_headers = {"Authorization": f"Bearer {reg_resp.json()['access_token']}"}

    # Before creating a gym, gym-scoped routes report unassigned
    assert client.get("/api/v1/dashboard/stats", headers=peak_headers).status_code == 403
    assert client.get("/api/v1/gyms", headers=peak_headers).json()["total"] == 0

    gym_resp = client.post(
        "/api/v1/gyms",
        headers=peak_headers,
        json={"name": "Peak Athletics", "address": "500 Peak Blvd", "contact_number": "555-9000"},
    )
    assert gym_resp.status_code == 201
    gym_id = gym_resp.json()["id"]

    # An admin cannot create a second gym
    dup_gym = client.post(
        "/api/v1/gyms",
        headers=peak_headers,
        json={"name": "Second Gym", "address": "999 Other St", "contact_number": "555-1111"},
    )
    assert dup_gym.status_code == 409

    # /auth/me now reflects the newly created gym_id
    assert client.get("/api/v1/auth/me", headers=peak_headers).json()["gym_id"] == gym_id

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

    plan_plus_resp = client.post(
        "/api/v1/plans",
        headers=peak_headers,
        json={
            "name": "Elite 90",
            "price": "120.00",
            "duration_in_days": 90,
            "description": "Three month membership",
        },
    )
    assert plan_plus_resp.status_code == 201
    plan_plus_id = plan_plus_resp.json()["id"]

    locker_resp = client.post(
        "/api/v1/lockers",
        headers=peak_headers,
        json={"locker_number": "PK-10"},
    )
    assert locker_resp.status_code == 201
    locker_id = locker_resp.json()["id"]

    # 3. Gym admin directly adds a member into Peak Athletics
    # Cross-gym plan selection is rejected!
    bad_member = client.post(
        "/api/v1/members",
        headers=peak_headers,
        json={
            "username": "sam_peak",
            "email": "sam.peak@example.com",
            "password": "SamPassword123!",
            "first_name": "Sam",
            "last_name": "Taylor",
            "membership_plan_id": seeded_env["plan1"].id,
        },
    )
    assert bad_member.status_code == 400

    member_resp = client.post(
        "/api/v1/members",
        headers=peak_headers,
        json={
            "username": "sam_peak",
            "email": "sam.peak@example.com",
            "password": "SamPassword123!",
            "first_name": "Sam",
            "last_name": "Taylor",
            "phone": "555-7777",
            "address": "44 Maple Ave",
            "membership_plan_id": plan_id,
            "is_active": False,
            "payment_method": "bank",
            "payment_status": "pending",
        },
    )
    assert member_resp.status_code == 201, member_resp.text
    sam_member = member_resp.json()
    sam_member_id = sam_member["id"]
    assert sam_member["gym_id"] == gym_id
    assert sam_member["is_active"] is False
    assert len(sam_member["payments"]) == 1
    pending_payment_id = sam_member["payments"][0]["id"]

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

    # 5. Member logs in & verifies active status, plans scoped to own gym, and locker
    sam_headers = login_and_get_headers(client, "sam_peak", "SamPassword123!")
    me_portal = client.get("/api/v1/member/me", headers=sam_headers)
    assert me_portal.status_code == 200
    portal_data = me_portal.json()["member"]
    assert portal_data["is_active"] is True
    assert portal_data["locker"]["locker_number"] == "PK-10"

    my_plans = client.get("/api/v1/plans", headers=sam_headers)
    assert my_plans.status_code == 200
    assert {p["id"] for p in my_plans.json()["items"]} == {plan_id, plan_plus_id}
    assert (
        client.get(f"/api/v1/plans?gym_id={seeded_env['gym1'].id}", headers=sam_headers).status_code
        == 403
    )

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

    # 7. Member cannot pick another gym's plan, and can only change plan within their own gym
    cross_gym_plan = client.post(
        "/api/v1/member/me/change-plan",
        headers=sam_headers,
        json={
            "membership_plan_id": seeded_env["plan1"].id,
            "payment_method": "cash",
        },
    )
    assert cross_gym_plan.status_code == 400

    change_resp = client.post(
        "/api/v1/member/me/change-plan",
        headers=sam_headers,
        json={
            "membership_plan_id": plan_plus_id,
            "payment_method": "cash",
        },
    )
    assert change_resp.status_code == 200
    assert change_resp.json()["gym_id"] == gym_id
    assert change_resp.json()["membership_plan_id"] == plan_plus_id
    assert change_resp.json()["locker"]["locker_number"] == "PK-10"
