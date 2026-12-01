from decimal import Decimal

from fastapi.testclient import TestClient

from tests.conftest import login_and_get_headers


def test_world_currencies_accepted_for_gyms(client: TestClient, seeded_env: dict) -> None:
    for code in ("JPY", "SAR", "CHF", "BRL", "PKR"):
        reg = client.post(
            "/api/v1/auth/register",
            json={
                "username": f"admin_{code.lower()}",
                "email": f"admin.{code.lower()}@example.com",
                "password": "Password123!",
                "first_name": "Studio",
                "last_name": code,
            },
        )
        assert reg.status_code == 201, reg.text
        headers = {"Authorization": f"Bearer {reg.json()['access_token']}"}
        res = client.post(
            "/api/v1/gyms",
            headers=headers,
            json={
                "name": f"Studio {code}",
                "address": "100 Global Blvd",
                "contact_number": "+1-555-0999",
                "currency": code,
                "is_active": True,
            },
        )
        assert res.status_code == 201, res.text
        assert res.json()["currency"] == code


def test_gym_expenses_net_profit_and_isolation(client: TestClient, seeded_env: dict) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    admin2_headers = login_and_get_headers(client, "admin2", seeded_env["password"])

    exp_res = client.post(
        "/api/v1/reports/expenses",
        headers=admin1_headers,
        json={
            "title": "Monthly Studio Lease",
            "category": "rent",
            "amount": "20.00",
            "notes": "Suite A",
        },
    )
    assert exp_res.status_code == 201, exp_res.text
    exp_id = exp_res.json()["id"]
    assert Decimal(exp_res.json()["amount"]) == Decimal("20.00")

    # Tenant isolation: admin2 cannot modify or delete gym1's expense
    patch_forbidden = client.patch(
        f"/api/v1/reports/expenses/{exp_id}",
        headers=admin2_headers,
        json={"title": "Tampered"},
    )
    assert patch_forbidden.status_code == 403

    del_forbidden = client.delete(
        f"/api/v1/reports/expenses/{exp_id}",
        headers=admin2_headers,
    )
    assert del_forbidden.status_code == 403

    # Reports aggregate membership revenue + expenses + net_profit
    report_res = client.get("/api/v1/reports/monthly?months=6", headers=admin1_headers)
    assert report_res.status_code == 200
    body = report_res.json()
    assert Decimal(body["total_expenses"]) == Decimal("20.00")
    assert Decimal(body["net_profit"]) == Decimal(body["total_revenue"]) - Decimal("20.00")

    # Expenses CSV export works
    csv_res = client.get("/api/v1/reports/export/expenses.csv", headers=admin1_headers)
    assert csv_res.status_code == 200
    assert "Monthly Studio Lease" in csv_res.text

    # Update & Delete expense works for owning admin
    upd = client.patch(
        f"/api/v1/reports/expenses/{exp_id}",
        headers=admin1_headers,
        json={"amount": "15.00"},
    )
    assert upd.status_code == 200
    assert Decimal(upd.json()["amount"]) == Decimal("15.00")

    dele = client.delete(f"/api/v1/reports/expenses/{exp_id}", headers=admin1_headers)
    assert dele.status_code == 200


def test_store_products_member_purchases_and_revenue_rollup(
    client: TestClient, seeded_env: dict
) -> None:
    admin1_headers = login_and_get_headers(client, "admin1", seeded_env["password"])
    admin2_headers = login_and_get_headers(client, "admin2", seeded_env["password"])
    member1_headers = login_and_get_headers(client, "member1", seeded_env["password"])
    member2_headers = login_and_get_headers(client, "member2", seeded_env["password"])

    # Admin1 adds a supplement and a drink
    whey_res = client.post(
        "/api/v1/store/products",
        headers=admin1_headers,
        json={
            "name": "Whey Protein Shake",
            "category": "supplement",
            "price": "5.00",
            "stock_quantity": 5,
            "description": "30g protein shake",
            "is_active": True,
        },
    )
    assert whey_res.status_code == 201, whey_res.text
    whey_id = whey_res.json()["id"]

    drink_res = client.post(
        "/api/v1/store/products",
        headers=admin1_headers,
        json={
            "name": "Electrolyte Drink",
            "category": "drink",
            "price": "3.00",
            "stock_quantity": 10,
            "is_active": True,
        },
    )
    assert drink_res.status_code == 201

    # Member1 sees gym1 items; Member2 (gym2) cannot buy gym1 items
    m1_list = client.get("/api/v1/store/products", headers=member1_headers)
    assert m1_list.status_code == 200
    assert any(p["id"] == whey_id for p in m1_list.json()["items"])

    cross_buy = client.post(
        "/api/v1/store/orders",
        headers=member2_headers,
        json={"product_id": whey_id, "quantity": 1, "payment_method": "card"},
    )
    assert cross_buy.status_code == 403

    # Member1 buys 2 Whey Shakes via card -> paid immediately & stock drops 5 -> 3
    buy_res = client.post(
        "/api/v1/store/orders",
        headers=member1_headers,
        json={"product_id": whey_id, "quantity": 2, "payment_method": "card"},
    )
    assert buy_res.status_code == 201, buy_res.text
    order = buy_res.json()
    assert order["status"] == "paid"
    assert Decimal(order["total_amount"]) == Decimal("10.00")

    # Insufficient stock blocked (3 remaining, request 4)
    too_many = client.post(
        "/api/v1/store/orders",
        headers=member1_headers,
        json={"product_id": whey_id, "quantity": 4, "payment_method": "card"},
    )
    assert too_many.status_code == 409

    # Store revenue appears in Admin1 Reports and Dashboard
    rep = client.get("/api/v1/reports/monthly", headers=admin1_headers).json()
    assert Decimal(rep["store_revenue"]) == Decimal("10.00")
    assert Decimal(rep["total_revenue"]) == Decimal(rep["membership_revenue"]) + Decimal("10.00")

    stats = client.get("/api/v1/dashboard/stats", headers=admin1_headers).json()
    assert Decimal(stats["revenue_this_month"]) >= Decimal("10.00")

    # Admin2 cannot modify Admin1's order
    forbidden_upd = client.patch(
        f"/api/v1/store/orders/{order['id']}",
        headers=admin2_headers,
        json={"status": "cancelled"},
    )
    assert forbidden_upd.status_code == 403

    # Admin1 cancels order -> stock restores 3 -> 5 & store revenue drops to 0.00
    cancel_res = client.patch(
        f"/api/v1/store/orders/{order['id']}",
        headers=admin1_headers,
        json={"status": "cancelled"},
    )
    assert cancel_res.status_code == 200
    assert cancel_res.json()["status"] == "cancelled"

    m1_after = client.get("/api/v1/store/products", headers=member1_headers).json()["items"]
    whey_after = next(p for p in m1_after if p["id"] == whey_id)
    assert whey_after["stock_quantity"] == 5

    rep_after = client.get("/api/v1/reports/monthly", headers=admin1_headers).json()
    assert Decimal(rep_after["store_revenue"]) == Decimal("0.00")
