from tests.conftest import auth


async def test_report_creation_tracks_and_lists(client, demo_token):
    created = await client.post(
        "/api/v1/city/reports",
        headers=auth(demo_token),
        json={
            "title": "گزارش تست یکپارچه",
            "category": "مشکلات روشنایی",
            "description": "چراغ خیابان چند شب است خاموش است و مسیر خطرناک شده.",
            "latitude": 35.7012,
            "longitude": 51.4111,
            "address": "تهران، خیابان تست",
        },
    )
    assert created.status_code == 201
    report = created.json()
    assert report["tracking_code"].startswith("HFZ-")
    assert report["status"] == "submitted"
    assert report["is_mine"] is True
    assert len(report["timeline"]) == 1

    mine = await client.get("/api/v1/city/reports/mine", headers=auth(demo_token))
    assert mine.status_code == 200
    assert any(item["id"] == report["id"] for item in mine.json()["items"])

    all_reports = await client.get("/api/v1/city/reports", headers=auth(demo_token))
    assert all_reports.status_code == 200
    assert all_reports.json()["total"] >= 11

    filtered = await client.get(
        "/api/v1/city/reports",
        params={"category": "مشکلات روشنایی"},
        headers=auth(demo_token),
    )
    assert filtered.status_code == 200
    assert all(item["category"] == "مشکلات روشنایی" for item in filtered.json()["items"])


async def test_normal_user_cannot_change_official_status(client, demo_token):
    mine = await client.get("/api/v1/city/reports/mine", headers=auth(demo_token))
    report_id = mine.json()["items"][0]["id"]
    response = await client.patch(
        f"/api/v1/city/reports/{report_id}",
        json={"status": "resolved", "note": "تلاش غیرمجاز"},
        headers=auth(demo_token),
    )
    assert response.status_code == 403


async def test_municipal_operator_can_change_status(client, municipal_token, demo_token):
    reports = await client.get("/api/v1/city/reports", headers=auth(demo_token))
    report_id = reports.json()["items"][0]["id"]
    response = await client.patch(
        f"/api/v1/city/reports/{report_id}",
        json={"status": "in_progress", "note": "تیم اجرایی در محل حاضر شد."},
        headers=auth(municipal_token),
    )
    assert response.status_code == 200
    assert response.json()["status"] == "in_progress"
    assert any(step["status"] == "in_progress" for step in response.json()["timeline"])


async def test_report_validation_rejects_bad_coordinates(client, demo_token):
    response = await client.post(
        "/api/v1/city/reports",
        headers=auth(demo_token),
        json={
            "category": "سایر موارد",
            "description": "توضیح کافی برای گزارش",
            "latitude": 200,
            "longitude": 51,
        },
    )
    assert response.status_code == 422
