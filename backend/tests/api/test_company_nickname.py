from fastapi.testclient import TestClient


def test_company_nickname_save_list_and_clear(client: TestClient):
    initial = client.get("/api/company/")
    assert initial.status_code == 200, initial.text
    profile = initial.json()
    assert profile["nickname"] is None

    updated = client.put(
        "/api/company/",
        json={
            "name": profile["name"],
            "nickname": "  Main Mart  ",
            "address": profile["address"],
            "gst": profile["gst"],
            "phone_number": profile["phone_number"],
            "currency_code": profile["currency_code"] or "INR",
        },
    )
    assert updated.status_code == 200, updated.text
    assert updated.json()["nickname"] == "Main Mart"

    companies = client.get("/api/company/companies")
    assert companies.status_code == 200, companies.text
    matched = [item for item in companies.json() if item["id"] == profile["id"]]
    assert matched and matched[0]["nickname"] == "Main Mart"

    cleared = client.put(
        "/api/company/",
        json={
            "name": profile["name"],
            "nickname": "   ",
            "address": profile["address"],
            "gst": profile["gst"],
            "phone_number": profile["phone_number"],
            "currency_code": profile["currency_code"] or "INR",
        },
    )
    assert cleared.status_code == 200, cleared.text
    assert cleared.json()["nickname"] is None
