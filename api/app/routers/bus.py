"""Public live bus endpoints used by the main FARAZ app."""

from __future__ import annotations

from datetime import timedelta

from fastapi import APIRouter, Query
from sqlalchemy import select

from app import models as m
from app.core.database import utcnow
from app.core.deps import CurrentUser, DbSession
from app.services.bus_service import public_bus_payload, route_payload

router = APIRouter(prefix="/bus", tags=["bus"])


@router.get("/live")
async def live_buses(user: CurrentUser, db: DbSession):
    now = utcnow()
    window = now - timedelta(seconds=900)
    drivers = (
        await db.execute(
            select(m.BusDriver)
            .where(
                m.BusDriver.is_active.is_(True),
                m.BusDriver.tracking_active.is_(True),
                m.BusDriver.last_location_at.is_not(None),
                m.BusDriver.last_location_at >= window,
            )
            .order_by(m.BusDriver.last_location_at.desc())
        )
    ).scalars().all()
    buses: list[dict] = []
    routes: dict[str, dict] = {}
    for driver in drivers:
        bus = await db.get(m.Bus, driver.bus_id)
        if bus is None or not bus.is_active:
            continue
        route = await db.get(m.BusRoute, bus.route_id)
        if route is None:
            continue
        location = (
            await db.execute(
                select(m.BusLocation)
                .where(m.BusLocation.driver_id == driver.id)
                .order_by(m.BusLocation.recorded_at.desc())
                .limit(1)
            )
        ).scalar_one_or_none()
        if location is None:
            continue
        buses.append(public_bus_payload(driver, bus, route, location, now=now))
        routes[route.id] = route_payload(route)
    return {
        "buses": buses,
        "routes": list(routes.values()),
        "server_time": now.isoformat(),
        "live_window_seconds": 900,
    }


@router.get("/routes")
async def public_routes(user: CurrentUser, db: DbSession, active: bool = Query(True)):
    query = select(m.BusRoute).order_by(m.BusRoute.number.asc())
    if active:
        query = query.where(m.BusRoute.is_active.is_(True))
    rows = (await db.execute(query)).scalars().all()
    return {"items": [route_payload(r) for r in rows]}
