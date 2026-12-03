"""SMS.ir Verify (pattern) client.

Docs: POST https://api.sms.ir/v1/send/verify
Headers: x-api-key, Content-Type: application/json
Body: { mobile, templateId, parameters: [{ name: "CODE", value: "..." }] }

The API key is never logged or returned to clients.
"""

from __future__ import annotations

import logging

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)


class SmsError(RuntimeError):
    """Raised when SMS.ir rejects a request or is unreachable."""


class SmsNotConfigured(SmsError):
    pass


def mask_mobile(mobile: str) -> str:
    value = (mobile or "").strip()
    if len(value) < 7:
        return "***"
    return f"{value[:4]}***{value[-3:]}"


def smsir_mobile(mobile: str) -> str:
    """sms.ir examples use the national number without the leading zero."""
    value = (mobile or "").strip().replace(" ", "").replace("-", "")
    if value.startswith("+98"):
        value = value[3:]
    elif value.startswith("0098"):
        value = value[4:]
    elif value.startswith("98") and len(value) == 12:
        value = value[2:]
    if value.startswith("0"):
        value = value[1:]
    return value


def build_verify_payload(mobile: str, code: str) -> dict:
    return {
        "mobile": smsir_mobile(mobile),
        "templateId": int(settings.smsir_template_id),
        "parameters": [
            {"name": settings.smsir_code_parameter or "CODE", "value": code},
        ],
    }


async def send_verify_code(mobile: str, code: str) -> dict:
    api_key = (settings.smsir_api_key or "").strip()
    if not api_key:
        raise SmsNotConfigured("SMS.ir API key is not configured")

    url = f"{settings.smsir_base_url.rstrip('/')}/send/verify"
    headers = {
        "x-api-key": api_key,
        "Content-Type": "application/json",
        "Accept": "application/json",
    }
    payload = build_verify_payload(mobile, code)

    try:
        async with httpx.AsyncClient(timeout=settings.sms_timeout_seconds) as client:
            response = await client.post(url, headers=headers, json=payload)
    except httpx.HTTPError as exc:
        logger.warning("SMS.ir request failed for %s: %s", mask_mobile(mobile), exc)
        raise SmsError("SMS.ir is unreachable") from exc

    try:
        body = response.json()
    except ValueError:
        body = {}

    status = body.get("status") if isinstance(body, dict) else None
    provider_message = body.get("message") if isinstance(body, dict) else None

    if response.status_code == 401:
        logger.error("SMS.ir rejected the API key (401)")
        raise SmsError("SMS.ir API key is invalid")
    if response.status_code == 429:
        logger.warning("SMS.ir rate limited the request for %s", mask_mobile(mobile))
        raise SmsError("SMS.ir rate limit exceeded")
    if response.status_code >= 500:
        logger.warning("SMS.ir server error %s for %s", response.status_code, mask_mobile(mobile))
        raise SmsError("SMS.ir server error")
    if status != 1:
        logger.warning(
            "SMS.ir logical error status=%s message=%s mobile=%s",
            status,
            provider_message,
            mask_mobile(mobile),
        )
        raise SmsError(provider_message or "SMS.ir rejected the message")

    logger.info("OTP SMS accepted by SMS.ir for %s", mask_mobile(mobile))
    data = body.get("data") if isinstance(body, dict) else None
    return data if isinstance(data, dict) else {}
