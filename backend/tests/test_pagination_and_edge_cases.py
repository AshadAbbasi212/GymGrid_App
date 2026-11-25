from datetime import timedelta

from fastapi.testclient import TestClient

from app.services.serializers import today_utc
from tests.conftest import login_and_get_headers


def test_public_endpoints_and_gym_requests(client: TestClient, seeded_env: dict) -> None:
    pub_resp = client.get("/api/v1/public/gyms?search=Alpha")
    assert pub_resp.status_code == 200
    items = pub_resp.json()["items"]
    assert len(items) == 1
    assert items[0]["name"] == "Alpha Gym"
    assert len(items[0]["plans"]) == 1

    req_resp = client.post(
        "/api/v1/public/gym-requests",
        json={
            "name": "Owner Inquiry",
            "email": "owner@example.com",
            "phone": "555-8888",
            "message": "Please register our new gym.",
        },
    )
    assert req_resp.status_code == 201
    req_id = req_resp.json()["id"]

    super_headers = login_and_get_headers(client, "superadmin", seeded_env["password"])
    list_req = client.get("/api/v1/gym-requests?status=pending", headers=super_headers)
    assert list_req.status_code == 200
    assert any(item["id"] == req_id for item in list_req.json()["items"])

    approve = client.patch(
        f"/api/v1/gym-requests/{req_id}",
        headers=super_headers,
        json={"status": "approved"},
    )
    assert approve.status_code == 200
    assert approve.json()["status"] == "approved"


def test_member_crud_filtering_pagination_and_guards(
    client: TestClient, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    plan1 = seeded_env["plan1"]
    locker1 = seeded_env["locker1"]

    # Create a new member directly via gym admin
    today = today_utc()
    create_resp = client.post(
        "/api/v1/members",
        headers=admin1_headers,
        json={
            "username": "created_member",
            "email": "created@example.com",
            "password": "Password123!",
            "first_name": "Created",
            "last_name": "Member",
            "phone": "555-3333",
            "address": "99 Test Lane",
            "membership_plan_id": plan1.id,
            "start_date": (today - timedelta(days=40)).isoformat(),
            "end_date": (today - timedelta(days=10)).isoformat(),
            "is_active": True,
            "payment_method": "cash",
            "payment_status": "paid",
        },
    )
    assert create_resp.status_code == 201, create_resp.text
    created_id = create_resp.json()["id"]

    # Filter expired members
    expired_resp = client.get("/api/v1/members?status=expired", headers=admin1_headers)
    assert expired_resp.status_code == 200
    assert [m["id"] for m in expired_resp.json()["items"]] == [created_id]

    # Pagination page_size=1
    page1 = client.get(
        "/api/v1/members?page=1&page_size=1&sort_by=name&sort_dir=asc",
        headers=admin1_headers,
    )
    assert page1.status_code == 200
    assert page1.json()["total"] == 2
    assert page1.json()["total_pages"] == 2
    assert len(page1.json()["items"]) == 1

    # Deactivate & Activate
    deact = client.post(f"/api/v1/members/{created_id}/deactivate", headers=admin1_headers)
    assert deact.status_code == 200
    assert deact.json()["is_active"] is False

    act = client.post(f"/api/v1/members/{created_id}/activate", headers=admin1_headers)
    assert act.status_code == 200
    assert act.json()["is_active"] is True

    # Cannot delete plan currently in use
    assert client.delete(f"/api/v1/plans/{plan1.id}", headers=admin1_headers).status_code == 409

    # Assign locker, check delete locker conflict, then delete member frees locker
    assert (
        client.post(
            f"/api/v1/lockers/{locker1.id}/assign",
            headers=admin1_headers,
            json={"member_id": created_id},
        ).status_code
        == 200
    )
    assert client.delete(f"/api/v1/lockers/{locker1.id}", headers=admin1_headers).status_code == 409
    assert client.delete(f"/api/v1/members/{created_id}", headers=admin1_headers).status_code == 200
    # Locker is now unassigned and deletable
    assert client.delete(f"/api/v1/lockers/{locker1.id}", headers=admin1_headers).status_code == 200

    # Duplicate locker number conflict
    assert (
        client.post(
            "/api/v1/lockers", headers=admin1_headers, json={"locker_number": "DUP-01"}
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/api/v1/lockers", headers=admin1_headers, json={"locker_number": "DUP-01"}
        ).status_code
        == 409
    )
