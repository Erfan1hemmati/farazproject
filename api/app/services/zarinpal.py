"""Zarinpal payment gateway client (v4 REST API)."""

from __future__ import annotations

import logging
from typing import Any

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)


class ZarinpalError(Exception):
    def __init__(self, message: str, code: int | None = None) -> None:
        super().__init__(message)
        self.message = message
        self.code = code


def _base() -> str:
    return settings.zarinpal_base_url.rstrip("/")


def callback_url() -> str:
    if settings.zarinpal_callback_url.strip():
        return settings.zarinpal_callback_url.strip()
    return (
        f"{settings.public_base_url.rstrip('/')}"
        f"{settings.api_prefix}/payments/zarinpal/callback"
    )


def start_pay_url(authority: str) -> str:
    return f"{_base()}/pg/StartPay/{authority}"


async def request_payment(
    *,
    amount_rial: int,
    description: str,
    mobile: str | None = None,
) -> str:
    payload: dict[str, Any] = {
        "merchant_id": settings.zarinpal_merchant_id,
        "amount": amount_rial,
        "callback_url": callback_url(),
        "description": description,
    }
    if mobile:
        payload["metadata"] = {"mobile": mobile}
    try:
        async with httpx.AsyncClient(timeout=25) as client:
            response = await client.post(
                f"{_base()}/pg/v4/payment/request.json", json=payload
            )
    except Exception as exc:  # noqa: BLE001
        raise ZarinpalError("ارتباط با درگاه زرین‌پال برقرار نشد.") from exc

    try:
        body = response.json()
    except ValueError as exc:
        raise ZarinpalError("پاسخ درگاه زرین‌پال قابل خواندن نبود.") from exc

    data = body.get("data") or {}
    errors = body.get("errors") or []
    code = data.get("code")
    if response.status_code == 200 and code == 100 and data.get("authority"):
        return str(data["authority"])

    message = "درخواست پرداخت از زرین‌پال ناموفق بود."
    if isinstance(errors, list) and errors and isinstance(errors[0], dict):
        message = str(errors[0].get("message") or message)
    elif isinstance(errors, dict):
        message = str(errors.get("message") or message)
    logger.warning("zarinpal request failed: status=%s body=%s", response.status_code, body)
    raise ZarinpalError(message, code if isinstance(code, int) else None)


async def verify_payment(*, amount_rial: int, authority: str) -> dict[str, Any]:
    payload = {
        "merchant_id": settings.zarinpal_merchant_id,
        "amount": amount_rial,
        "authority": authority,
    }
    try:
        async with httpx.AsyncClient(timeout=25) as client:
            response = await client.post(
                f"{_base()}/pg/v4/payment/verify.json", json=payload
            )
    except Exception as exc:  # noqa: BLE001
        raise ZarinpalError("ارتباط با درگاه زرین‌پال برقرار نشد.") from exc

    try:
        body = response.json()
    except ValueError as exc:
        raise ZarinpalError("پاسخ درگاه زرین‌پال قابل خواندن نبود.") from exc

    data = body.get("data") or {}
    errors = body.get("errors") or []
    code = data.get("code")
    if code in (100, 101):
        return data
    message = "تأیید پرداخت ناموفق بود."
    if isinstance(errors, list) and errors and isinstance(errors[0], dict):
        message = str(errors[0].get("message") or message)
    elif isinstance(errors, dict):
        message = str(errors.get("message") or message)
    logger.warning("zarinpal verify failed: status=%s body=%s", response.status_code, body)
    raise ZarinpalError(message, code if isinstance(code, int) else None)
