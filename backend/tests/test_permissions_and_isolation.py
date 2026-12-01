from fastapi.testclient import TestClient

from tests.conftest import login_and_get_headers


def test_role_based_access_control(client: TestClient, seeded_env: dict) -> None:
    member_headers = login_and_get_headers(client, "member1", seeded_env["password"])
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])

    # Unauthenticated access rejected
    assert client.get("/api/v1/members").status_code == 401

    # Member cannot access gym admin endpoints or create gyms
    assert client.get("/api/v1/members", headers=member_headers).status_code == 403
    assert client.post(
        "/api/v1/gyms",
        headers=member_headers,
        json={"name": "Rogue Gym", "address": "Nowhere", "contact_number": "12345"},
    ).status_code == 403

    # Existing gym admin already has a gym and cannot create a second gym
    assert client.post(
        "/api/v1/gyms",
        headers=admin1_headers,
        json={"name": "Rogue Gym", "address": "Nowhere", "contact_number": "12345"},
    ).status_code == 409

    # Removed super-admin endpoints return 404
    assert client.get("/api/v1/gym-admins", headers=admin1_headers).status_code == 404
    assert client.get("/api/v1/gym-requests", headers=admin1_headers).status_code == 404

    # Newly registered gym admin can create their own gym directly
    reg_resp = client.post(
        "/api/v1/auth/register",
        json={
            "username": "gamma_admin",
            "email": "gamma@example.com",
            "password": "Password123!",
            "first_name": "Gamma",
            "last_name": "Owner",
        },
    )
    assert reg_resp.status_code == 201
    gamma_headers = {"Authorization": f"Bearer {reg_resp.json()['access_token']}"}
    resp = client.post(
        "/api/v1/gyms",
        headers=gamma_headers,
        json={"name": "Gamma Gym", "address": "303 Gamma Way", "contact_number": "333-333-3333"},
    )
    assert resp.status_code == 201


def test_cross_gym_isolation_for_gym_admin(client: TestClient, seeded_env: dict) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    gym2 = seeded_env["gym2"]
    member2 = seeded_env["member2"]
    plan2 = seeded_env["plan2"]
    payment2 = seeded_env["payment2"]
    locker2 = seeded_env["locker2"]
    locker1 = seeded_env["locker1"]

    # List endpoints only return gym1 items
    members_resp = client.get("/api/v1/members", headers=admin1_headers)
    assert members_resp.status_code == 200
    assert [m["id"] for m in members_resp.json()["items"]] == [seeded_env["member1"].id]

    # Filtering by another gym_id is forbidden
    assert (
        client.get(f"/api/v1/members?gym_id={gym2.id}", headers=admin1_headers).status_code == 403
    )
    assert client.get(f"/api/v1/plans?gym_id={gym2.id}", headers=admin1_headers).status_code == 403
    assert (
        client.get(f"/api/v1/payments?gym_id={gym2.id}", headers=admin1_headers).status_code == 403
    )
    assert (
        client.get(f"/api/v1/lockers?gym_id={gym2.id}", headers=admin1_headers).status_code == 403
    )

    # Reading or mutating another gym's entities is forbidden
    assert client.get(f"/api/v1/gyms/{gym2.id}", headers=admin1_headers).status_code == 403
    assert client.get(f"/api/v1/members/{member2.id}", headers=admin1_headers).status_code == 403
    assert (
        client.post(f"/api/v1/members/{member2.id}/deactivate", headers=admin1_headers).status_code
        == 403
    )
    assert client.get(f"/api/v1/plans/{plan2.id}", headers=admin1_headers).status_code == 403
    assert (
        client.patch(
            f"/api/v1/plans/{plan2.id}",
            headers=admin1_headers,
            json={"name": "Hacked Plan"},
        ).status_code
        == 403
    )
    assert client.get(f"/api/v1/payments/{payment2.id}", headers=admin1_headers).status_code == 403
    assert (
        client.patch(
            f"/api/v1/payments/{payment2.id}",
            headers=admin1_headers,
            json={"status": "paid"},
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"/api/v1/lockers/{locker2.id}/assign",
            headers=admin1_headers,
            json={"member_id": member2.id},
        ).status_code
        == 403
    )
    # Assigning gym1 locker to gym2 member is also rejected
    assert (
        client.post(
            f"/api/v1/lockers/{locker1.id}/assign",
            headers=admin1_headers,
            json={"member_id": member2.id},
        ).status_code
        == 403
    )
