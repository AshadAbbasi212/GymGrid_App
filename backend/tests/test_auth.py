from fastapi.testclient import TestClient

from tests.conftest import login_and_get_headers


def test_register_login_refresh_and_me(client: TestClient) -> None:
    reg_resp = client.post(
        "/api/v1/auth/register",
        json={
            "username": "newmember",
            "email": "newmember@example.com",
            "password": "StrongPassword123!",
            "first_name": "New",
            "last_name": "Member",
        },
    )
    assert reg_resp.status_code == 201, reg_resp.text
    data = reg_resp.json()
    assert data["user"]["role"] == "gym_admin"
    assert data["user"]["gym_id"] is None
    assert data["access_token"]
    assert data["refresh_token"]

    headers = {"Authorization": f"Bearer {data['access_token']}"}
    me_resp = client.get("/api/v1/auth/me", headers=headers)
    assert me_resp.status_code == 200
    assert me_resp.json()["username"] == "newmember"

    # Login by email also works
    login_resp = client.post(
        "/api/v1/auth/login",
        json={"username": "newmember@example.com", "password": "StrongPassword123!"},
    )
    assert login_resp.status_code == 200

    # Refresh token flow
    refresh_resp = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": data["refresh_token"]},
    )
    assert refresh_resp.status_code == 200
    assert refresh_resp.json()["access_token"]


def test_change_password_revokes_previous_tokens(client: TestClient) -> None:
    reg_resp = client.post(
        "/api/v1/auth/register",
        json={
            "username": "pwuser",
            "email": "pwuser@example.com",
            "password": "OldPassword123!",
            "first_name": "Pw",
            "last_name": "User",
        },
    )
    assert reg_resp.status_code == 201
    old_access = reg_resp.json()["access_token"]
    old_refresh = reg_resp.json()["refresh_token"]

    change_resp = client.post(
        "/api/v1/auth/change-password",
        headers={"Authorization": f"Bearer {old_access}"},
        json={
            "current_password": "OldPassword123!",
            "new_password": "NewPassword456!",
        },
    )
    assert change_resp.status_code == 200

    # Old tokens are revoked via token_version bump
    assert (
        client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {old_access}"}).status_code
        == 401
    )
    assert (
        client.post("/api/v1/auth/refresh", json={"refresh_token": old_refresh}).status_code == 401
    )

    # New password works
    new_headers = login_and_get_headers(client, "pwuser", "NewPassword456!")
    assert client.get("/api/v1/auth/me", headers=new_headers).status_code == 200


def test_duplicate_registration_rejected(client: TestClient) -> None:
    payload = {
        "username": "dupuser",
        "email": "dup@example.com",
        "password": "StrongPassword123!",
        "first_name": "Dup",
        "last_name": "User",
    }
    assert client.post("/api/v1/auth/register", json=payload).status_code == 201
    assert client.post("/api/v1/auth/register", json=payload).status_code == 409
