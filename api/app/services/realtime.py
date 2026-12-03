"""Event bridge to the NestJS realtime gateway.

Preferred transport is Redis pub/sub (`hamafza:events`) so multiple gateway
instances can fan out events. When Redis is not configured, a direct HTTP call
to the gateway is used. Both paths are best-effort: REST remains the source of
truth and realtime failures must never break a request.
"""

import json
import logging

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)


async def push_notification(user_id: str, title: str, body: str, category: str = "system") -> None:
    event = {
        "event": "notification",
        "type": "notification",
        "user_id": user_id,
        "title": title,
        "body": body,
        "category": category,
    }
    if settings.redis_url:
        try:
            import redis.asyncio as aioredis

            client = aioredis.from_url(settings.redis_url)
            try:
                await client.publish("hamafza:events", json.dumps(event, ensure_ascii=False))
            finally:
                await client.aclose()
            return
        except Exception as exc:  # noqa: BLE001
            logger.debug("redis realtime publish skipped: %s", exc)

    if not settings.realtime_url:
        return
    try:
        async with httpx.AsyncClient(timeout=2.5) as client:
            await client.post(
                f"{settings.realtime_url.rstrip('/')}/internal/notify",
                headers={"X-Internal-Key": settings.realtime_internal_key},
                json={
                    "user_id": user_id,
                    "title": title,
                    "body": body,
                    "category": category,
                },
            )
    except Exception as exc:  # noqa: BLE001
        logger.debug("realtime HTTP push skipped: %s", exc)
