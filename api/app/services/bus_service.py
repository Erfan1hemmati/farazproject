"""Public bus tracking helpers and realtime fan-out."""

from __future__ import annotations

import logging
import math
from datetime import datetime

import httpx

from app import models as m
from app.core.config import settings

logger = logging.getLogger(__name__)

LIVE_SECONDS = 35
DELAYED_SECONDS = 120


def bus_status(age_seconds: float) -> str:
    if age_seconds <= LIVE_SECONDS:
        return "live"
    if age_seconds <= DELAYED_SECONDS:
        return "delayed"
    return "stale"


def distance_to_polyline_m(lat: float, lon: float, geometry: list) -> float:
    """Approximate shortest distance (metres) from a point to a [lat, lng] polyline."""
    points = [
        (float(point[0]), float(point[1]))
        for point in (geometry or [])
        if isinstance(point, (list, tuple)) and len(point) >= 2
    ]
    if len(points) < 2:
        return 0.0
    meters_lat = 111_320.0
    meters_lon = 111_320.0 * math.cos(math.radians(lat))
    best = float("inf")
    for i in range(1, len(points)):
        ax = (points[i - 1][1] - lon) * meters_lon
        ay = (points[i - 1][0] - lat) * meters_lat
        bx = (points[i][1] - lon) * meters_lon
        by = (points[i][0] - lat) * meters_lat
        dx, dy = bx - ax, by - ay
        length_sq = dx * dx + dy * dy
        if length_sq <= 0:
            px, py = ax, ay
        else:
            t = max(0.0, min(1.0, -(ax * dx + ay * dy) / length_sq))
            px, py = ax + dx * t, ay + dy * t
        best = min(best, math.hypot(px, py))
    return best


def route_payload(route: m.BusRoute) -> dict:
    return {
        "id": route.id,
        "name": route.name,
        "number": route.number,
        "color": route.color,
        "geometry": list(route.geometry or []),
        "stops": list(route.stops or []),
    }


def public_bus_payload(
    driver: m.BusDriver,
    bus: m.Bus,
    route: m.BusRoute,
    location: m.BusLocation,
    *,
    now: datetime,
) -> dict:
    age = max(0.0, (now - driver.last_location_at).total_seconds()) if driver.last_location_at else None
    return {
        "bus_id": bus.id,
        "license_plate": bus.license_plate,
        "color": bus.color,
        "model": bus.model,
        "driver_name": driver.full_name,
        "route": route_payload(route),
        "latitude": location.latitude,
        "longitude": location.longitude,
        "accuracy": location.accuracy,
        "speed": location.speed,
        "heading": location.heading,
        "altitude": location.altitude,
        "recorded_at": location.recorded_at.isoformat() if location.recorded_at else None,
        "last_update_at": driver.last_location_at.isoformat() if driver.last_location_at else None,
        "age_seconds": int(age) if age is not None else None,
        "status": bus_status(age or 0),
    }


async def broadcast_bus_update(payload: dict) -> None:
    """Fan out a public bus position through the realtime gateway (best effort)."""
    if not settings.realtime_url:
        return
    try:
        async with httpx.AsyncClient(timeout=2.5) as client:
            await client.post(
                f"{settings.realtime_url.rstrip('/')}/internal/broadcast",
                headers={"X-Internal-Key": settings.realtime_internal_key},
                json={"event": "bus_location", "data": payload},
            )
    except Exception as exc:  # noqa: BLE001
        logger.debug("bus realtime broadcast skipped: %s", exc)
