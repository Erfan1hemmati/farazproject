from tests.conftest import auth


async def test_profile_update_and_stats(client, demo_token):
    me = await client.get("/api/v1/users/me", headers=auth(demo_token))
    assert me.status_code == 200
    stats = me.json()["stats"]
    assert stats["ideas"] >= 2
    assert stats["reports"] >= 2
    assert stats["courses"] >= 1

    updated = await client.patch(
        "/api/v1/users/me",
        headers=auth(demo_token),
        json={"bio": "علاقه‌مند به شهر هوشمند و محصولات دیجیتال.", "city": "تهران"},
    )
    assert updated.status_code == 200
    assert "شهر هوشمند" in updated.json()["bio"]

    activity = await client.get("/api/v1/users/me/activity", headers=auth(demo_token))
    assert activity.status_code == 200
    assert "stats" in activity.json()


async def test_profile_rejects_invalid_avatar_url(client, demo_token):
    response = await client.patch(
        "/api/v1/users/me",
        headers=auth(demo_token),
        json={"avatar_url": "javascript:alert(1)"},
    )
    assert response.status_code == 422
