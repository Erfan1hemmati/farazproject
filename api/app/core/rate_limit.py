"""Tiny in-memory sliding-window rate limiter for sensitive endpoints.

For multi-instance production deployments back this with Redis; the interface is
kept intentionally small so swapping in a Redis counter is straightforward.
"""

import time
from collections import defaultdict, deque

from fastapi import Request
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.responses import JSONResponse

LIMITS: dict[str, tuple[int, int]] = {
    "/api/v1/auth/send-otp": (10, 60),
    "/api/v1/auth/register": (10, 60),
    "/api/v1/auth/verify-otp": (20, 60),
    "/api/v1/ai/chat": (30, 60),
    "/api/v1/uploads": (30, 60),
}


class RateLimitMiddleware(BaseHTTPMiddleware):
    def __init__(self, app):
        super().__init__(app)
        self._hits: dict[str, deque[float]] = defaultdict(deque)

    async def dispatch(self, request: Request, call_next):
        path = request.url.path
        rule = LIMITS.get(path)
        if rule is None:
            return await call_next(request)
        limit, window = rule
        key = f"{path}:{request.client.host if request.client else 'unknown'}"
        now = time.monotonic()
        bucket = self._hits[key]
        while bucket and now - bucket[0] > window:
            bucket.popleft()
        if len(bucket) >= limit:
            return JSONResponse(
                status_code=429,
                content={"detail": "تعداد درخواست‌ها زیاد است. کمی بعد دوباره تلاش کن."},
            )
        bucket.append(now)
        return await call_next(request)
