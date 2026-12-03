import json

import httpx
import pytest

from app.core.config import settings
from app.services import sms as sms_service
from tests.conftest import auth


def _mock_client(monkeypatch, handler):
    transport = httpx.MockTransport(handler)
    real_client = httpx.AsyncClient

    def factory(*args, **kwargs):
        kwargs["transport"] = transport
        return real_client(*args, **kwargs)

    monkeypatch.setattr(sms_service.httpx, "AsyncClient", factory)


async def test_smsir_verify_payload_and_no_dev_code_leak(client, monkeypatch):
    captured = {}

    def handler(request: httpx.Request) -> httpx.Response:
        payload = json.loads(request.content)
        captured["payload"] = payload
        captured["api_key"] = request.headers.get("x-api-key")
        return httpx.Response(
            200,
            json={
                "status": 1,
                "message": "موفق",
                "data": {"messageId": 123456, "cost": 1.0},
            },
        )

    _mock_client(monkeypatch, handler)
    monkeypatch.setattr(settings, "smsir_api_key", "test-smsir-key")
    monkeypatch.setattr(settings, "dev_mode", False)

    mobile = "09125557777"
    profile = {
        "first_name": "کاربر",
        "last_name": "پیامک",
        "mobile": mobile,
        "city": "تهران",
        "interests": ["فناوری"],
    }
    started = await client.post(
        "/api/v1/auth/register",
        json={k: v for k, v in profile.items() if k != "interests"} | {"interests": ["فناوری"]},
    )
    assert started.status_code == 200
    body = started.json()
    assert body["dev_code"] is None
    assert captured["payload"]["templateId"] == 261257
    assert captured["payload"]["mobile"] == "9125557777"
    assert captured["payload"]["parameters"][0]["name"] == "CODE"
    code = captured["payload"]["parameters"][0]["value"]
    assert len(code) == 6 and code.isdigit()
    assert captured["api_key"] == "test-smsir-key"

    verified = await client.post(
        "/api/v1/auth/verify-otp",
        json={"mobile": mobile, "code": code, "purpose": "register", "profile": profile},
    )
    assert verified.status_code == 200
    data = verified.json()
    assert data["access_token"]
    me = await client.get("/api/v1/users/me", headers=auth(data["access_token"]))
    assert me.status_code == 200
    assert me.json()["first_name"] == "کاربر"


async def test_smsir_failure_returns_safe_error(client, monkeypatch):
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json={"status": 0, "message": "خطای سامانه", "data": None},
        )

    _mock_client(monkeypatch, handler)
    monkeypatch.setattr(settings, "smsir_api_key", "test-smsir-key")
    monkeypatch.setattr(settings, "dev_mode", False)

    response = await client.post(
        "/api/v1/auth/register",
        json={
            "first_name": "کاربر",
            "last_name": "ناموفق",
            "mobile": "09125557778",
            "city": "تهران",
            "interests": [],
        },
    )
    assert response.status_code == 502
    assert "پیامک" in response.json()["detail"]


async def test_missing_sms_configuration_is_not_silently_faked(client, monkeypatch):
    monkeypatch.setattr(settings, "smsir_api_key", "")
    monkeypatch.setattr(settings, "dev_mode", False)

    response = await client.post(
        "/api/v1/auth/register",
        json={
            "first_name": "کاربر",
            "last_name": "بدون‌سرویس",
            "mobile": "09125557779",
            "city": "تهران",
            "interests": [],
        },
    )
    assert response.status_code == 503


def test_sms_payload_builder_normalizes_mobile(monkeypatch):
    monkeypatch.setattr(settings, "smsir_template_id", 261257)
    monkeypatch.setattr(settings, "smsir_code_parameter", "CODE")
    payload = sms_service.build_verify_payload("09123456789", "654321")
    assert payload["mobile"] == "9123456789"
    assert payload["templateId"] == 261257
    assert payload["parameters"] == [{"name": "CODE", "value": "654321"}]
