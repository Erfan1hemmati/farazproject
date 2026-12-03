from tests.conftest import auth

MOBILE = "09125550001"


async def test_health(client):
    response = await client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


async def test_registration_requires_real_otp_verification(client):
    start = await client.post(
        "/api/v1/auth/register",
        json={
            "first_name": "نازنین",
            "last_name": "احمدی",
            "mobile": MOBILE,
            "city": "تهران",
            "interests": ["فناوری"],
        },
    )
    assert start.status_code == 200
    payload = start.json()
    assert payload["is_new_user"] is True
    assert payload["dev_code"]

    wrong = await client.post(
        "/api/v1/auth/verify-otp",
        json={"mobile": MOBILE, "code": "000000", "purpose": "register"},
    )
    assert wrong.status_code == 400

    profile = {
        "first_name": "نازنین",
        "last_name": "احمدی",
        "mobile": MOBILE,
        "city": "تهران",
        "interests": ["فناوری"],
    }
    verified = await client.post(
        "/api/v1/auth/verify-otp",
        json={
            "mobile": MOBILE,
            "code": payload["dev_code"],
            "purpose": "register",
            "profile": profile,
        },
    )
    assert verified.status_code == 200
    data = verified.json()
    assert data["access_token"]
    assert data["refresh_token"]
    assert data["user"]["first_name"] == "نازنین"
    assert data["user"]["stats"]["ideas"] == 0

    me = await client.get("/api/v1/users/me", headers=auth(data["access_token"]))
    assert me.status_code == 200
    assert me.json()["mobile"] == MOBILE


async def test_login_existing_user_and_refresh_rotation(client):
    sent = await client.post(
        "/api/v1/auth/send-otp", json={"mobile": MOBILE, "purpose": "login"}
    )
    assert sent.status_code == 200
    assert sent.json()["is_new_user"] is False

    verified = await client.post(
        "/api/v1/auth/verify-otp",
        json={"mobile": MOBILE, "code": sent.json()["dev_code"], "purpose": "login"},
    )
    assert verified.status_code == 200
    tokens = verified.json()

    refreshed = await client.post(
        "/api/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert refreshed.status_code == 200
    new_tokens = refreshed.json()
    assert new_tokens["access_token"] != tokens["access_token"]

    reused = await client.post(
        "/api/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert reused.status_code == 401

    me = await client.get("/api/v1/users/me", headers=auth(new_tokens["access_token"]))
    assert me.status_code == 200


async def test_login_unknown_number_routes_to_registration_without_sms(client):
    sent = await client.post(
        "/api/v1/auth/send-otp", json={"mobile": "09125559999", "purpose": "login"}
    )
    assert sent.status_code == 200
    assert sent.json()["is_new_user"] is True
    assert sent.json()["dev_code"] is None
    # No OTP is created for an unknown login; the client must register first.
    verified = await client.post(
        "/api/v1/auth/verify-otp",
        json={"mobile": "09125559999", "code": "123456", "purpose": "login"},
    )
    assert verified.status_code == 400


async def test_invalid_mobile_is_rejected(client):
    response = await client.post(
        "/api/v1/auth/send-otp", json={"mobile": "12345", "purpose": "login"}
    )
    assert response.status_code == 422


async def test_protected_endpoint_requires_token(client):
    response = await client.get("/api/v1/users/me")
    assert response.status_code == 401
