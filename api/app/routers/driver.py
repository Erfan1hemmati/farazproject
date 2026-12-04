"""Driver authentication and GPS tracking endpoints."""

from __future__ import annotations

import asyncio
from datetime import datetime, timedelta, timezone
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import select

from app import models as m
from app.core.config import settings
from app.core.database import utcnow
from app.core.deps import CurrentDriver, DbSession
from app.core.passwords import verify_password
from app.core.security import create_driver_token
from app.services.bus_service import (
    broadcast_bus_update,
    distance_to_polyline_m,
    public_bus_payload,
)

router = APIRouter(prefix="/driver", tags=["driver"])

_last_receipt: dict[str, datetime] = {}


class DriverLoginIn(BaseModel):
    driver_code: str = Field(min_length=2, max_length=40)
    password: str = Field(min_length=1, max_length=80)


async def _driver_profile(driver: m.BusDriver, db: DbSession) -> dict:
    bus = await db.get(m.Bus, driver.bus_id)
    route = await db.get(m.BusRoute, bus.route_id) if bus else None
    return {
        "id": driver.id,
        "full_name": driver.full_name,
        "driver_code": driver.driver_code,
        "bus": {
            "id": bus.id,
            "license_plate": bus.license_plate,
            "color": bus.color,
            "model": bus.model,
            "vehicle_identifier": bus.vehicle_identifier,
        }
        if bus
        else None,
        "route": {
            "id": route.id,
            "name": route.name,
            "number": route.number,
            "geometry": list(route.geometry or []),
            "stops": list(route.stops or []),
        }
        if route
        else None,
        "tracking": {
            "active": driver.tracking_active,
            "started_at": driver.tracking_started_at,
            "last_location_at": driver.last_location_at,
        },
        "config": {
            "interval_seconds": settings.driver_location_interval_seconds,
            "distance_filter_meters": settings.driver_location_distance_filter_meters,
            "stale_seconds": settings.bus_live_window_seconds,
        },
    }


@router.post("/login")
async def driver_login(payload: DriverLoginIn, db: DbSession):
    driver = (
        await db.execute(
            select(m.BusDriver).where(m.BusDriver.driver_code == payload.driver_code.strip().upper())
        )
    ).scalar_one_or_none()
    if driver is None or not verify_password(payload.password, driver.password_hash):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="کد راننده یا رمز عبور درست نیست.")
    if not driver.is_active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="حساب راننده غیرفعال است. با شهرداری تماس بگیر.")
    if driver.is_simulated:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="این حساب تستی است و ورود دستی ندارد.")
    token, expires = create_driver_token(driver.id, driver.token_version)
    return {
        "access_token": token,
        "token_type": "bearer",
        "expires_in": expires,
        "driver": await _driver_profile(driver, db),
    }


@router.get("/me")
async def driver_me(driver: CurrentDriver, db: DbSession):
    return await _driver_profile(driver, db)


@router.post("/tracking/start")
async def start_tracking(driver: CurrentDriver, db: DbSession):
    if not driver.is_active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="حساب راننده غیرفعال است.")
    was_active = driver.tracking_active
    if not was_active:
        driver.tracking_active = True
        driver.tracking_started_at = utcnow()
        driver.last_location_at = None
    await db.commit()
    await db.refresh(driver)
    return {
        "ok": True,
        "tracking": {"active": True, "started_at": driver.tracking_started_at},
        "config": {
            "interval_seconds": settings.driver_location_interval_seconds,
            "distance_filter_meters": settings.driver_location_distance_filter_meters,
            "stale_seconds": settings.bus_live_window_seconds,
        },
    }


@router.post("/tracking/stop")
async def stop_tracking(driver: CurrentDriver, db: DbSession):
    driver.tracking_active = False
    await db.commit()
    return {"ok": True, "tracking": {"active": False}}


class LocationIn(BaseModel):
    latitude: float
    longitude: float
    accuracy: float | None = None
    speed: float | None = None
    heading: float | None = None
    altitude: float | None = None
    recorded_at: datetime | None = None


@router.post("/locations")
async def submit_location(payload: LocationIn, driver: CurrentDriver, db: DbSession):
    if not driver.is_active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="حساب راننده غیرفعال است.")
    if not driver.tracking_active:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="جلسه ردیابی فعال نیست.")

    now = utcnow()
    last = _last_receipt.get(driver.id)
    if last is not None and (now - last).total_seconds() < 1.0:
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, detail="تعداد به‌روزرسانی‌ها زیاد است.")
    if not (-90 <= payload.latitude <= 90 and -180 <= payload.longitude <= 180):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="مختصات معتبر نیست.")
    if payload.accuracy is not None and (payload.accuracy < 0 or payload.accuracy > 2000):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="دقت موقعیت معتبر نیست.")
    if payload.speed is not None and payload.speed < 0:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="سرعت معتبر نیست.")
    if payload.heading is not None and not (0 <= payload.heading <= 360):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="جهت حرکت معتبر نیست.")

    recorded = payload.recorded_at or now
    if recorded.tzinfo is None:
        recorded = recorded.replace(tzinfo=timezone.utc)
    if recorded > now + timedelta(minutes=2) or recorded < now - timedelta(minutes=15):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="زمان موقعیت معتبر نیست.")

    bus = await db.get(m.Bus, driver.bus_id)
    if bus is None or not bus.is_active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="اتوبوس تخصیص‌یافته فعال نیست.")
    route = await db.get(m.BusRoute, bus.route_id)
    if route is None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="خط اتوبوس تعریف نشده است.")
    if route.geometry and len(route.geometry) >= 2:
        distance = distance_to_polyline_m(payload.latitude, payload.longitude, route.geometry)
        if distance > settings.driver_route_tolerance_meters:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="موقعیت گزارش‌شده خارج از مسیر تخصیص‌یافته این راننده است.",
            )

    location = m.BusLocation(
        driver_id=driver.id,
        bus_id=bus.id,
        latitude=payload.latitude,
        longitude=payload.longitude,
        accuracy=payload.accuracy,
        speed=payload.speed,
        heading=payload.heading,
        altitude=payload.altitude,
        recorded_at=recorded,
    )
    db.add(location)
    driver.last_location_at = now
    await db.flush()
    await db.commit()
    _last_receipt[driver.id] = now

    public = public_bus_payload(driver, bus, route, location, now=now)
    asyncio.create_task(broadcast_bus_update(public))
    return {
        "ok": True,
        "status": public["status"],
        "received_at": now,
        "last_update_at": driver.last_location_at,
    }
