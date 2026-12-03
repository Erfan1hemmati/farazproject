from tests.conftest import auth


async def test_ai_chat_uses_labelled_demo_mode_without_key(client, demo_token):
    response = await client.post(
        "/api/v1/ai/chat",
        json={"message": "برای مسیر شغلی‌ام راهنمایی می‌خوام"},
        headers=auth(demo_token),
    )
    assert response.status_code == 200
    data = response.json()
    assert data["mode"] == "demo"
    assert data["conversation_id"]
    assert "شغل" in data["message"]["content"] or "مسیر" in data["message"]["content"]

    conversation = await client.get(
        f"/api/v1/ai/conversations/{data['conversation_id']}", headers=auth(demo_token)
    )
    assert conversation.status_code == 200
    assert len(conversation.json()["messages"]) == 2

    listing = await client.get("/api/v1/ai/conversations", headers=auth(demo_token))
    assert listing.status_code == 200
    assert any(item["id"] == data["conversation_id"] for item in listing.json()["items"])


async def test_ai_conversation_isolation(client):
    from tests.conftest import token_for

    t1 = await token_for("09120000001")
    t2 = await token_for("09120000002")
    created = await client.post(
        "/api/v1/ai/chat", json={"message": "سلام"}, headers=auth(t1)
    )
    conversation_id = created.json()["conversation_id"]
    forbidden = await client.get(
        f"/api/v1/ai/conversations/{conversation_id}", headers=auth(t2)
    )
    assert forbidden.status_code == 404


async def test_upload_rejects_non_images(client, demo_token):
    response = await client.post(
        "/api/v1/uploads",
        files={"file": ("notes.txt", b"hello world", "text/plain")},
        headers=auth(demo_token),
    )
    assert response.status_code == 415


async def test_upload_accepts_real_png(client, demo_token):
    # 1x1 transparent PNG
    png = bytes.fromhex(
        "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
        "0000000a49444154789c6360000002000154a24f5f0000000049454e44ae426082"
    )
    response = await client.post(
        "/api/v1/uploads",
        files={"file": ("pixel.png", png, "image/png")},
        headers=auth(demo_token),
    )
    assert response.status_code == 200
    assert response.json()["url"].startswith("/static/uploads/")
