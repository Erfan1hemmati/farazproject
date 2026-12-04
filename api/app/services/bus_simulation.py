"""Demo bot buses that move along their assigned route geometry.

Simulation is opt-in per driver (`BusDriver.is_simulated`). The loop writes real
BusLocation rows and broadcasts them through the same realtime path as driver
updates, so the public map exercises the production pipeline — it is not mock UI
data.
"""

from __future__ import annotations

import asyncio
import logging
import math
import random
from datetime import datetime

from sqlalchemy import select

from app import models as m
from app.core.config import settings
from app.core.database import SessionLocal, utcnow
from app.core.passwords import generate_driver_code, generate_driver_password, hash_password
from app.services.bus_service import broadcast_bus_update, public_bus_payload

logger = logging.getLogger(__name__)
_state: dict[str, tuple[float, int]] = {}

DEMO_ROUTES: list[dict] = [
    {
        "name": "خط دمو ۱ · کرج مرکزی",
        "number": "DEMO-1",
        "color": "#2563EB",
        "geometry": [[35.8400, 50.9800], [35.8450, 50.9950], [35.8500, 51.0100]],
        "stops": [
            {"name": "میدان کرج", "lat": 35.8400, "lng": 50.9800},
            {"name": "بلوار طالقانی", "lat": 35.8500, "lng": 51.0100},
        ],
    },
    {
        "name": "خط دمو ۲ · فردیس",
        "number": "DEMO-2",
        "color": "#DC2626",
        "geometry": [[35.7247, 50.9826], [35.7350, 50.9650], [35.7480, 50.9450]],
        "stops": [
            {"name": "فردیس مرکزی", "lat": 35.7247, "lng": 50.9826},
            {"name": "بلوار امام خمینی", "lat": 35.7480, "lng": 50.9450},
        ],
    },
    {
        "name": "خط دمو ۳ · مهرشهر",
        "number": "DEMO-3",
        "color": "#16A34A",
        "geometry": [[35.7833, 50.9333], [35.7950, 50.9500], [35.8080, 50.9700]],
        "stops": [
            {"name": "مهرشهر", "lat": 35.7833, "lng": 50.9333},
            {"name": "بلوار ارم", "lat": 35.8080, "lng": 50.9700},
        ],
    },
    {
        "name": "خط دمو ۴ · محمدشهر",
        "number": "DEMO-4",
        "color": "#7C3AED",
        "geometry": [[35.7497, 50.8832], [35.7650, 50.9050], [35.7800, 50.9250]],
        "stops": [
            {"name": "محمدشهر", "lat": 35.7497, "lng": 50.8832},
            {"name": "بلوار شهید سلیمانی", "lat": 35.7800, "lng": 50.9250},
        ],
    },
]


async def ensure_demo_fleet() -> int:
    """Create a small labelled demo fleet when the simulator is enabled.

    The fleet is only created when no simulated driver already exists, so it is
    safe to run on every startup and never duplicates demo data. Real routes,
    buses and drivers are left untouched.
    """
    async with SessionLocal() as db:
        existing = (
            await db.execute(
                select(m.BusDriver.id).where(m.BusDriver.is_simulated.is_(True)).limit(1)
            )
        ).first()
        if existing is not None:
            return 0

        created = 0
        for index, spec in enumerate(DEMO_ROUTES, start=1):
            route = (
                await db.execute(select(m.BusRoute).where(m.BusRoute.number == spec["number"]))
            ).scalar_one_or_none()
            if route is None:
                route = m.BusRoute(
                    name=spec["name"],
                    number=spec["number"],
                    color=spec["color"],
                    geometry=spec["geometry"],
                    stops=spec["stops"],
                    is_active=True,
                )
                db.add(route)
                await db.flush()

            plate = f"دمو {index:02d}"
            bus = (
                await db.execute(select(m.Bus).where(m.Bus.license_plate == plate))
            ).scalar_one_or_none()
            if bus is None:
                bus = m.Bus(
                    license_plate=plate,
                    color="دمو",
                    model="اتوبوس شبیه‌سازی‌شده",
                    vehicle_identifier=f"DEMO-BUS-{index}",
                    route_id=route.id,
                    is_active=True,
                )
                db.add(bus)
                await db.flush()
            else:
                bus.route_id = route.id
                bus.is_active = True

            driver = (
                await db.execute(select(m.BusDriver).where(m.BusDriver.bus_id == bus.id))
            ).scalar_one_or_none()
            if driver is None:
                code = generate_driver_code()
                while (
                    await db.execute(select(m.BusDriver.id).where(m.BusDriver.driver_code == code))
                ).first():
                    code = generate_driver_code()
                driver = m.BusDriver(
                    full_name=f"راننده دمو {index}",
                    driver_code=code,
                    phone="",
                    password_hash=hash_password(generate_driver_password()),
                    bus_id=bus.id,
                    is_active=True,
                    is_simulated=True,
                    tracking_active=True,
                    tracking_started_at=utcnow(),
                )
                db.add(driver)
            else:
                driver.is_active = True
                driver.is_simulated = True
                driver.tracking_active = True
                if driver.tracking_started_at is None:
                    driver.tracking_started_at = utcnow()
            created += 1

        await db.commit()
        return created


def _haversine_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    radius = 6_371_000.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dlat = p2 - p1
    dlon = math.radians(lon2 - lon1)
    a = math.sin(dlat / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dlon / 2) ** 2
    return 2 * radius * math.asin(min(1.0, math.sqrt(a)))


def _bearing(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dlon = math.radians(lon2 - lon1)
    y = math.sin(dlon) * math.cos(p2)
    x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dlon)
    return (math.degrees(math.atan2(y, x)) + 360) % 360


def _prepare(geometry: list[list[float]]) -> tuple[list[float], float]:
    cumulative = [0.0]
    for i in range(1, len(geometry)):
        cumulative.append(
            cumulative[-1]
            + _haversine_m(
                geometry[i - 1][0], geometry[i - 1][1], geometry[i][0], geometry[i][1]
            )
        )
    return cumulative, cumulative[-1]


def _position_at(
    geometry: list[list[float]], cumulative: list[float], total: float, distance: float
) -> tuple[float, float, float]:
    if total <= 0:
        return geometry[0][0], geometry[0][1], 0
    distance = max(0.0, min(total, distance))
    index = 1
    while index < len(cumulative) and cumulative[index] < distance:
        index += 1
    if index >= len(geometry):
        index = len(geometry) - 1
    start = geometry[index - 1]
    end = geometry[index]
    segment = cumulative[index] - cumulative[index - 1]
    t = 0 if segment <= 0 else (distance - cumulative[index - 1]) / segment
    lat = start[0] + (end[0] - start[0]) * t
    lon = start[1] + (end[1] - start[1]) * t
    return lat, lon, _bearing(start[0], start[1], end[0], end[1])


async def _simulate_once(interval: float) -> None:
    speed_mps = max(1.0, settings.demo_bus_speed_kmh * 1000 / 3600)
    step = speed_mps * interval
    async with SessionLocal() as db:
        rows = (
            await db.execute(
                select(m.BusDriver, m.Bus, m.BusRoute)
                .join(m.Bus, m.Bus.id == m.BusDriver.bus_id)
                .join(m.BusRoute, m.BusRoute.id == m.Bus.route_id)
                .where(
                    m.BusDriver.is_simulated.is_(True),
                    m.BusDriver.is_active.is_(True),
                    m.Bus.is_active.is_(True),
                    m.BusRoute.is_active.is_(True),
                )
            )
        ).all()
        now = utcnow()
        broadcasts: list[dict] = []
        for driver, bus, route in rows:
            geometry = [
                [float(point[0]), float(point[1])]
                for point in (route.geometry or [])
                if isinstance(point, (list, tuple)) and len(point) >= 2
            ]
            if len(geometry) < 2:
                continue
            cumulative, total = _prepare(geometry)
            if total <= 0:
                continue
            current = _state.get(driver.id)
            if current is None:
                current = (random.random() * total, 1)
            distance, direction = current
            distance += step * direction
            if distance > total:
                distance = max(0.0, total - (distance - total))
                direction = -1
            elif distance < 0:
                distance = min(total, -distance)
                direction = 1
            _state[driver.id] = (distance, direction)
            lat, lon, heading = _position_at(geometry, cumulative, total, distance)
            location = m.BusLocation(
                driver_id=driver.id,
                bus_id=bus.id,
                latitude=lat,
                longitude=lon,
                accuracy=round(random.uniform(4.0, 12.0), 1),
                speed=round(speed_mps, 2),
                heading=round(heading, 1),
                altitude=None,
                recorded_at=now,
            )
            db.add(location)
            driver.last_location_at = now
            driver.tracking_active = True
            if driver.tracking_started_at is None:
                driver.tracking_started_at = now
            await db.flush()
            broadcasts.append(public_bus_payload(driver, bus, route, location, now=now))
        await db.commit()
    for payload in broadcasts:
        asyncio.create_task(broadcast_bus_update(payload))


async def simulate_buses_loop() -> None:
    interval = max(1, settings.demo_bus_simulation_interval_seconds)
    try:
        created = await ensure_demo_fleet()
        if created:
            logger.info("demo fleet created (%s routes)", created)
    except Exception as exc:  # noqa: BLE001
        logger.warning("demo fleet bootstrap failed: %s", exc)
    await asyncio.sleep(interval)
    logger.info("demo bus simulation started (interval=%ss)", interval)
    while True:
        try:
            await _simulate_once(float(interval))
        except asyncio.CancelledError:
            raise
        except Exception as exc:  # noqa: BLE001
            logger.warning("demo bus simulation tick failed: %s", exc)
        await asyncio.sleep(interval)
