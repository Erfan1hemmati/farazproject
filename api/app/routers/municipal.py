"""Municipal operator panel API.

Focused on city reports and citizen ideas. It intentionally does not expose user
profile/contact data — municipal operators only see the operational content they
need.
"""

from __future__ import annotations

import asyncio
from datetime import datetime, timedelta
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import func, or_, select

from app import models as m
from app.core.config import settings
from app.core.database import utcnow
from app.core.deps import DbSession, require_roles
from app.core.passwords import hash_password, generate_driver_code, generate_driver_password
from app.core.security import create_access_token
from app.services.bus_service import bus_status, route_payload
from app.services.realtime import push_notification

router = APIRouter(prefix="/municipal", tags=["municipal"])
MunicipalUser = Annotated[m.User, Depends(require_roles(m.ROLE_MUNICIPAL, m.ROLE_ADMIN))]

STATUSES = {"submitted", "under_review", "referred", "in_progress", "resolved"}


def _count(db, model, *conditions):
    query = select(func.count()).select_from(model)
    if conditions:
        query = query.where(*conditions)
    return query


async def _count_value(db: DbSession, model, *conditions) -> int:
    return int((await db.execute(_count(db, model, *conditions))).scalar_one())


def _report_dict(report: m.CityReport, timeline: list[dict] | None = None) -> dict:
    return {
        "id": report.id,
        "tracking_code": report.tracking_code,
        "title": report.title,
        "category": report.category,
        "description": report.description,
        "latitude": report.latitude,
        "longitude": report.longitude,
        "address": report.address,
        "image_urls": list(report.image_urls or []),
        "status": report.status,
        "created_at": report.created_at,
        "updated_at": report.updated_at,
        "timeline": timeline or [],
    }


def _idea_dict(idea: m.Idea) -> dict:
    return {
        "id": idea.id,
        "title": idea.title,
        "summary": idea.summary,
        "category": idea.category,
        "city": idea.city,
        "like_count": idea.like_count,
        "comment_count": idea.comment_count,
        "collaboration_open": idea.collaboration_open,
        "hidden": idea.deleted_at is not None,
        "created_at": idea.created_at,
    }


async def _timeline(db: DbSession, report_id: str) -> list[dict]:
    rows = (
        await db.execute(
            select(m.ReportStatusHistory)
            .where(m.ReportStatusHistory.report_id == report_id)
            .order_by(m.ReportStatusHistory.created_at.asc())
        )
    ).scalars().all()
    return [{"status": r.status, "note": r.note, "created_at": r.created_at} for r in rows]


class MunicipalLoginIn(BaseModel):
    password: str = Field(min_length=1, max_length=200)


@router.post("/login")
async def municipal_login(payload: MunicipalLoginIn, db: DbSession):
    if payload.password != settings.municipal_panel_password:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="رمز عبور پنل شهرداری درست نیست.")
    operator = (
        await db.execute(
            select(m.User)
            .where(m.User.role == m.ROLE_MUNICIPAL, m.User.deleted_at.is_(None))
            .order_by(m.User.created_at.asc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if operator is None:
        operator = m.User(
            first_name="اپراتور",
            last_name="شهری",
            mobile="09120000008",
            city="کرج",
            role=m.ROLE_MUNICIPAL,
            verified=True,
        )
        db.add(operator)
        await db.commit()
        await db.refresh(operator)
    token, expires = create_access_token(operator.id, operator.role)
    return {
        "access_token": token,
        "token_type": "bearer",
        "expires_in": expires,
        "user": {
            "id": operator.id,
            "full_name": f"{operator.first_name} {operator.last_name}".strip(),
            "role": operator.role,
        },
    }


@router.get("/me")
async def municipal_me(user: MunicipalUser):
    return {"id": user.id, "full_name": f"{user.first_name} {user.last_name}".strip(), "role": user.role}


@router.get("/stats")
async def municipal_stats(user: MunicipalUser, db: DbSession):
    total = await _count_value(db, m.CityReport)
    resolved = await _count_value(db, m.CityReport, m.CityReport.status == "resolved")
    open_count = await _count_value(
        db, m.CityReport, m.CityReport.status.in_(["submitted", "under_review", "referred", "in_progress"])
    )
    today_start = datetime.combine(utcnow().date(), datetime.min.time())
    week_start = today_start - timedelta(days=6)
    reports_today = await _count_value(db, m.CityReport, m.CityReport.created_at >= today_start)
    reports_week = await _count_value(db, m.CityReport, m.CityReport.created_at >= week_start)
    ideas_total = await _count_value(db, m.Idea, m.Idea.deleted_at.is_(None))
    ideas_open = await _count_value(
        db, m.Idea, m.Idea.deleted_at.is_(None), m.Idea.collaboration_open.is_(True)
    )
    open_statuses = ["submitted", "under_review", "referred", "in_progress"]
    overdue_cutoff = utcnow() - timedelta(days=7)
    overdue_reports = await _count_value(
        db,
        m.CityReport,
        m.CityReport.status.in_(open_statuses),
        m.CityReport.created_at < overdue_cutoff,
    )
    stale_tracking = await _count_value(
        db,
        m.BusDriver,
        m.BusDriver.is_active.is_(True),
        m.BusDriver.tracking_active.is_(True),
        or_(
            m.BusDriver.last_location_at.is_(None),
            m.BusDriver.last_location_at < utcnow() - timedelta(minutes=2),
        ),
    )

    status_map = dict(
        (await db.execute(select(m.CityReport.status, func.count()).group_by(m.CityReport.status))).all()
    )
    category_map = dict(
        (await db.execute(select(m.CityReport.category, func.count()).group_by(m.CityReport.category))).all()
    )

    start = utcnow().date() - timedelta(days=6)
    rows = (
        await db.execute(
            select(func.date(m.CityReport.created_at), func.count())
            .where(m.CityReport.created_at >= datetime.combine(start, datetime.min.time()))
            .group_by(func.date(m.CityReport.created_at))
        )
    ).all()
    found = {str(day): int(count) for day, count in rows}
    series = [
        {"date": str(start + timedelta(days=i)), "count": found.get(str(start + timedelta(days=i)), 0)}
        for i in range(7)
    ]

    recent_reports = (
        await db.execute(
            select(m.CityReport).order_by(m.CityReport.created_at.desc()).limit(6)
        )
    ).scalars().all()
    recent_ideas = (
        await db.execute(
            select(m.Idea)
            .where(m.Idea.deleted_at.is_(None))
            .order_by(m.Idea.created_at.desc())
            .limit(6)
        )
    ).scalars().all()

    return {
        "totals": {
            "reports": total,
            "open_reports": open_count,
            "resolved_reports": resolved,
            "reports_today": reports_today,
            "reports_week": reports_week,
            "ideas": ideas_total,
            "ideas_collaboration": ideas_open,
            "active_buses": await _count_value(db, m.Bus, m.Bus.is_active.is_(True)),
            "active_drivers": await _count_value(db, m.BusDriver, m.BusDriver.is_active.is_(True)),
            "tracking_now": await _count_value(db, m.BusDriver, m.BusDriver.tracking_active.is_(True)),
            "overdue_reports": overdue_reports,
            "stale_tracking": stale_tracking,
        },
        "report_status": status_map,
        "report_categories": category_map,
        "reports_series": series,
        "recent_reports": [_report_dict(r) for r in recent_reports],
        "recent_ideas": [_idea_dict(i) for i in recent_ideas],
        "resolved_rate": round((resolved / total) * 100) if total else 0,
    }


@router.get("/reports")
async def list_reports(
    user: MunicipalUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(300, ge=1, le=300),
    status_filter: str | None = Query(None, alias="status"),
    category: str | None = None,
    search: str | None = None,
):
    query = select(m.CityReport)
    if status_filter and status_filter != "all":
        query = query.where(m.CityReport.status == status_filter)
    if category and category not in ("all", ""):
        query = query.where(m.CityReport.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.CityReport.title.ilike(like),
                m.CityReport.description.ilike(like),
                m.CityReport.address.ilike(like),
                m.CityReport.tracking_code.ilike(like),
            )
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.CityReport.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return {
        "items": [_report_dict(r) for r in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


@router.get("/reports/{report_id}")
async def report_detail(report_id: str, user: MunicipalUser, db: DbSession):
    report = await db.get(m.CityReport, report_id)
    if report is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="گزارش یافت نشد.")
    return _report_dict(report, await _timeline(db, report_id))


class MunicipalReportStatusIn(BaseModel):
    status: str
    note: str = ""


@router.patch("/reports/{report_id}")
async def update_report_status(
    report_id: str,
    payload: MunicipalReportStatusIn,
    user: MunicipalUser,
    db: DbSession,
):
    if payload.status not in STATUSES:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="وضعیت گزارش معتبر نیست.")
    report = await db.get(m.CityReport, report_id)
    if report is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="گزارش یافت نشد.")
    report.status = payload.status
    db.add(
        m.ReportStatusHistory(
            report_id=report.id,
            status=payload.status,
            note=payload.note.strip(),
            changed_by_id=user.id,
        )
    )
    db.add(
        m.Notification(
            user_id=report.author_id,
            title="وضعیت گزارش تو به‌روزرسانی شد",
            body=f"گزارش «{report.title}» ({report.tracking_code}) وضعیت جدیدی دریافت کرد.",
            category="report",
        )
    )
    await db.commit()
    asyncio.create_task(
        push_notification(
            report.author_id,
            "وضعیت گزارش تو به‌روزرسانی شد",
            f"گزارش «{report.title}» ({report.tracking_code}) وضعیت جدیدی دریافت کرد.",
            "report",
        )
    )
    return {"ok": True}


@router.get("/ideas")
async def list_ideas(
    user: MunicipalUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(100, ge=1, le=200),
    search: str | None = None,
    visibility: str = "all",
):
    query = select(m.Idea)
    if visibility == "hidden":
        query = query.where(m.Idea.deleted_at.is_not(None))
    elif visibility == "visible":
        query = query.where(m.Idea.deleted_at.is_(None))
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.Idea.title.ilike(like),
                m.Idea.summary.ilike(like),
                m.Idea.category.ilike(like),
                m.Idea.city.ilike(like),
            )
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Idea.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return {
        "items": [_idea_dict(i) for i in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


class MunicipalIdeaUpdateIn(BaseModel):
    hidden: bool | None = None
    collaboration_open: bool | None = None


@router.patch("/ideas/{idea_id}")
async def update_idea(idea_id: str, payload: MunicipalIdeaUpdateIn, user: MunicipalUser, db: DbSession):
    idea = await db.get(m.Idea, idea_id)
    if idea is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    if payload.hidden is not None:
        idea.deleted_at = utcnow() if payload.hidden else None
    if payload.collaboration_open is not None:
        idea.collaboration_open = payload.collaboration_open
    await db.commit()
    return _idea_dict(idea)


# --------------------------------------------------------------- fleet CRUD
def _route_dict(route: m.BusRoute) -> dict:
    return {
        "id": route.id,
        "name": route.name,
        "number": route.number,
        "color": route.color,
        "geometry": list(route.geometry or []),
        "stops": list(route.stops or []),
        "is_active": route.is_active,
        "created_at": route.created_at,
    }


def _bus_dict(bus: m.Bus, route: m.BusRoute | None, driver: m.BusDriver | None = None) -> dict:
    return {
        "id": bus.id,
        "license_plate": bus.license_plate,
        "color": bus.color,
        "model": bus.model,
        "vehicle_identifier": bus.vehicle_identifier,
        "route_id": bus.route_id,
        "route": {"id": route.id, "name": route.name, "number": route.number} if route else None,
        "driver": {"id": driver.id, "full_name": driver.full_name, "driver_code": driver.driver_code}
        if driver
        else None,
        "is_active": bus.is_active,
        "created_at": bus.created_at,
    }


def _driver_dict(driver: m.BusDriver, bus: m.Bus | None, route: m.BusRoute | None) -> dict:
    return {
        "id": driver.id,
        "full_name": driver.full_name,
        "driver_code": driver.driver_code,
        "phone": driver.phone,
        "bus_id": driver.bus_id,
        "bus": {"id": bus.id, "license_plate": bus.license_plate, "color": bus.color, "model": bus.model}
        if bus
        else None,
        "route": {"id": route.id, "name": route.name, "number": route.number} if route else None,
        "is_active": driver.is_active,
        "is_simulated": driver.is_simulated,
        "tracking_active": driver.tracking_active,
        "tracking_started_at": driver.tracking_started_at,
        "last_location_at": driver.last_location_at,
        "created_at": driver.created_at,
    }


class RouteIn(BaseModel):
    name: str = Field(min_length=2, max_length=160)
    number: str = Field(min_length=1, max_length=60)
    color: str = "#246BFE"
    geometry: list = []
    stops: list = []
    is_active: bool = True


def _validate_color(value: str) -> str:
    import re

    color = (value or "").strip()
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="رنگ خط معتبر نیست.")
    return color.upper()


def _validate_geometry(geometry: list) -> list:
    points = []
    for point in geometry or []:
        if isinstance(point, (list, tuple)) and len(point) >= 2:
            try:
                lat, lng = float(point[0]), float(point[1])
            except (TypeError, ValueError):
                raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="مختصات مسیر معتبر نیست.")
            if not (-90 <= lat <= 90 and -180 <= lng <= 180):
                raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="مختصات مسیر معتبر نیست.")
            points.append([lat, lng])
    if len(points) < 2:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="مسیر باید حداقل دو نقطه داشته باشد.")
    return points


def _validate_stops(stops: list) -> list:
    result = []
    for stop in stops or []:
        if isinstance(stop, dict):
            try:
                lat, lng = float(stop.get("lat")), float(stop.get("lng"))
            except (TypeError, ValueError):
                continue
            result.append({"name": str(stop.get("name") or "ایستگاه"), "lat": lat, "lng": lng})
        elif isinstance(stop, (list, tuple)) and len(stop) >= 3:
            try:
                lat, lng = float(stop[1]), float(stop[2])
            except (TypeError, ValueError):
                continue
            result.append({"name": str(stop[0]), "lat": lat, "lng": lng})
    return result


@router.get("/routes")
async def list_routes(user: MunicipalUser, db: DbSession):
    rows = (await db.execute(select(m.BusRoute).order_by(m.BusRoute.created_at.desc()))).scalars().all()
    return {"items": [_route_dict(r) for r in rows]}


@router.post("/routes", status_code=status.HTTP_201_CREATED)
async def create_route(payload: RouteIn, user: MunicipalUser, db: DbSession):
    number = payload.number.strip()
    exists = (await db.execute(select(m.BusRoute).where(m.BusRoute.number == number))).scalar_one_or_none()
    if exists is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="شماره خط قبلاً ثبت شده است.")
    route = m.BusRoute(
        name=payload.name.strip(),
        number=number,
        color=_validate_color(payload.color),
        geometry=_validate_geometry(payload.geometry),
        stops=_validate_stops(payload.stops),
        is_active=payload.is_active,
    )
    db.add(route)
    await db.commit()
    await db.refresh(route)
    return _route_dict(route)


@router.patch("/routes/{route_id}")
async def update_route(route_id: str, payload: RouteIn, user: MunicipalUser, db: DbSession):
    route = await db.get(m.BusRoute, route_id)
    if route is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خط اتوبوس یافت نشد.")
    number = payload.number.strip()
    other = (
        await db.execute(select(m.BusRoute).where(m.BusRoute.number == number, m.BusRoute.id != route_id))
    ).scalar_one_or_none()
    if other is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="شماره خط قبلاً ثبت شده است.")
    route.name = payload.name.strip()
    route.number = number
    route.color = _validate_color(payload.color)
    route.geometry = _validate_geometry(payload.geometry)
    route.stops = _validate_stops(payload.stops)
    route.is_active = payload.is_active
    await db.commit()
    await db.refresh(route)
    return _route_dict(route)


@router.delete("/routes/{route_id}")
async def deactivate_route(route_id: str, user: MunicipalUser, db: DbSession):
    route = await db.get(m.BusRoute, route_id)
    if route is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خط اتوبوس یافت نشد.")
    assigned = (await db.execute(select(m.Bus.id).where(m.Bus.route_id == route_id).limit(1))).first()
    if assigned is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="این خط به اتوبوس تخصیص داده شده و قابل حذف نیست.")
    route.is_active = False
    await db.commit()
    return {"ok": True}


class BusIn(BaseModel):
    license_plate: str = Field(min_length=2, max_length=30)
    color: str = ""
    model: str = ""
    vehicle_identifier: str = Field(min_length=2, max_length=80)
    route_id: str
    is_active: bool = True


async def _bus_by_plate(db: DbSession, plate: str, exclude_id: str | None = None):
    query = select(m.Bus).where(m.Bus.license_plate == plate)
    if exclude_id:
        query = query.where(m.Bus.id != exclude_id)
    return (await db.execute(query)).scalar_one_or_none()


@router.get("/buses")
async def list_buses(user: MunicipalUser, db: DbSession):
    rows = (
        await db.execute(
            select(m.Bus, m.BusRoute)
            .join(m.BusRoute, m.BusRoute.id == m.Bus.route_id)
            .order_by(m.Bus.created_at.desc())
        )
    ).all()
    drivers = (
        await db.execute(select(m.BusDriver).where(m.BusDriver.bus_id.in_([b.id for b, _ in rows])))
    ).scalars().all() if rows else []
    driver_by_bus = {d.bus_id: d for d in drivers}
    return {"items": [_bus_dict(bus, route, driver_by_bus.get(bus.id)) for bus, route in rows]}


@router.post("/buses", status_code=status.HTTP_201_CREATED)
async def create_bus(payload: BusIn, user: MunicipalUser, db: DbSession):
    plate = payload.license_plate.strip().upper()
    if await _bus_by_plate(db, plate):
        raise HTTPException(status.HTTP_409_CONFLICT, detail="پلاک اتوبوس قبلاً ثبت شده است.")
    duplicate = (
        await db.execute(
            select(m.Bus).where(m.Bus.vehicle_identifier == payload.vehicle_identifier.strip())
        )
    ).scalar_one_or_none()
    if duplicate is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="شناسه خودرو قبلاً ثبت شده است.")
    route = await db.get(m.BusRoute, payload.route_id)
    if route is None or not route.is_active:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="خط انتخابی معتبر نیست.")
    bus = m.Bus(
        license_plate=plate,
        color=payload.color.strip(),
        model=payload.model.strip(),
        vehicle_identifier=payload.vehicle_identifier.strip(),
        route_id=payload.route_id,
        is_active=payload.is_active,
    )
    db.add(bus)
    await db.commit()
    await db.refresh(bus)
    return _bus_dict(bus, route)


@router.patch("/buses/{bus_id}")
async def update_bus(bus_id: str, payload: BusIn, user: MunicipalUser, db: DbSession):
    bus = await db.get(m.Bus, bus_id)
    if bus is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="اتوبوس یافت نشد.")
    plate = payload.license_plate.strip().upper()
    if await _bus_by_plate(db, plate, exclude_id=bus_id):
        raise HTTPException(status.HTTP_409_CONFLICT, detail="پلاک اتوبوس قبلاً ثبت شده است.")
    duplicate = (
        await db.execute(
            select(m.Bus).where(
                m.Bus.vehicle_identifier == payload.vehicle_identifier.strip(), m.Bus.id != bus_id
            )
        )
    ).scalar_one_or_none()
    if duplicate is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="شناسه خودرو قبلاً ثبت شده است.")
    route = await db.get(m.BusRoute, payload.route_id)
    if route is None or not route.is_active:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="خط انتخابی معتبر نیست.")
    bus.license_plate = plate
    bus.color = payload.color.strip()
    bus.model = payload.model.strip()
    bus.vehicle_identifier = payload.vehicle_identifier.strip()
    bus.route_id = payload.route_id
    bus.is_active = payload.is_active
    await db.commit()
    await db.refresh(bus)
    driver = (
        await db.execute(select(m.BusDriver).where(m.BusDriver.bus_id == bus.id))
    ).scalar_one_or_none()
    return _bus_dict(bus, route, driver)


@router.delete("/buses/{bus_id}")
async def deactivate_bus(bus_id: str, user: MunicipalUser, db: DbSession):
    bus = await db.get(m.Bus, bus_id)
    if bus is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="اتوبوس یافت نشد.")
    assigned = (
        await db.execute(select(m.BusDriver.id).where(m.BusDriver.bus_id == bus_id).limit(1))
    ).first()
    if assigned is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="ابتدا راننده این اتوبوس را جدا کن.")
    bus.is_active = False
    await db.commit()
    return {"ok": True}


class DriverIn(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    phone: str = ""
    bus_id: str
    is_active: bool = True
    is_simulated: bool = False
    password: str | None = Field(default=None, min_length=6, max_length=80)


async def _driver_result(driver: m.BusDriver, db: DbSession) -> dict:
    bus = await db.get(m.Bus, driver.bus_id)
    route = await db.get(m.BusRoute, bus.route_id) if bus else None
    return _driver_dict(driver, bus, route)


@router.get("/drivers")
async def list_drivers(user: MunicipalUser, db: DbSession):
    rows = (
        await db.execute(
            select(m.BusDriver, m.Bus, m.BusRoute)
            .join(m.Bus, m.Bus.id == m.BusDriver.bus_id)
            .join(m.BusRoute, m.BusRoute.id == m.Bus.route_id)
            .order_by(m.BusDriver.created_at.desc())
        )
    ).all()
    return {"items": [_driver_dict(driver, bus, route) for driver, bus, route in rows]}


@router.post("/drivers", status_code=status.HTTP_201_CREATED)
async def create_driver(payload: DriverIn, user: MunicipalUser, db: DbSession):
    bus = await db.get(m.Bus, payload.bus_id)
    if bus is None or not bus.is_active:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="اتوبوس انتخابی معتبر نیست.")
    assigned = (
        await db.execute(select(m.BusDriver).where(m.BusDriver.bus_id == payload.bus_id))
    ).scalar_one_or_none()
    if assigned is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="این اتوبوس قبلاً راننده دارد.")
    code = generate_driver_code()
    while (await db.execute(select(m.BusDriver.id).where(m.BusDriver.driver_code == code))).first():
        code = generate_driver_code()
    password = payload.password or generate_driver_password()
    driver = m.BusDriver(
        full_name=payload.full_name.strip(),
        driver_code=code,
        phone=payload.phone.strip(),
        password_hash=hash_password(password),
        bus_id=payload.bus_id,
        is_active=payload.is_active,
        is_simulated=payload.is_simulated,
    )
    if payload.is_simulated:
        driver.tracking_active = True
        driver.tracking_started_at = utcnow()
    db.add(driver)
    await db.commit()
    await db.refresh(driver)
    data = await _driver_result(driver, db)
    data["credentials"] = {"driver_code": code, "password": password}
    return data


@router.patch("/drivers/{driver_id}")
async def update_driver(driver_id: str, payload: DriverIn, user: MunicipalUser, db: DbSession):
    driver = await db.get(m.BusDriver, driver_id)
    if driver is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="راننده یافت نشد.")
    bus = await db.get(m.Bus, payload.bus_id)
    if bus is None or not bus.is_active:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="اتوبوس انتخابی معتبر نیست.")
    other = (
        await db.execute(
            select(m.BusDriver).where(m.BusDriver.bus_id == payload.bus_id, m.BusDriver.id != driver_id)
        )
    ).scalar_one_or_none()
    if other is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="این اتوبوس قبلاً راننده دارد.")
    was_simulated = driver.is_simulated
    driver.full_name = payload.full_name.strip()
    driver.phone = payload.phone.strip()
    driver.bus_id = payload.bus_id
    driver.is_active = payload.is_active
    driver.is_simulated = payload.is_simulated
    if payload.is_simulated:
        driver.tracking_active = True
        if driver.tracking_started_at is None:
            driver.tracking_started_at = utcnow()
    elif was_simulated:
        driver.tracking_active = False
    if payload.password:
        driver.password_hash = hash_password(payload.password)
        driver.token_version += 1
    if not payload.is_active:
        driver.tracking_active = False
        driver.token_version += 1
    await db.commit()
    await db.refresh(driver)
    return await _driver_result(driver, db)


@router.delete("/drivers/{driver_id}")
async def deactivate_driver(driver_id: str, user: MunicipalUser, db: DbSession):
    driver = await db.get(m.BusDriver, driver_id)
    if driver is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="راننده یافت نشد.")
    driver.is_active = False
    driver.tracking_active = False
    driver.token_version += 1
    await db.commit()
    return {"ok": True}


@router.post("/drivers/{driver_id}/reset-password")
async def reset_driver_password(driver_id: str, user: MunicipalUser, db: DbSession):
    driver = await db.get(m.BusDriver, driver_id)
    if driver is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="راننده یافت نشد.")
    password = generate_driver_password()
    driver.password_hash = hash_password(password)
    driver.token_version += 1
    await db.commit()
    return {"driver_code": driver.driver_code, "password": password}


# ------------------------------------------------------------- live fleet
@router.get("/fleet/live")
async def fleet_live(user: MunicipalUser, db: DbSession):
    now = utcnow()
    window = now - timedelta(minutes=15)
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
        age = max(0.0, (now - driver.last_location_at).total_seconds()) if driver.last_location_at else 0
        buses.append(
            {
                "bus_id": bus.id,
                "license_plate": bus.license_plate,
                "color": bus.color,
                "model": bus.model,
                "driver": {
                    "id": driver.id,
                    "full_name": driver.full_name,
                    "driver_code": driver.driver_code,
                    "phone": driver.phone,
                },
                "route": route_payload(route),
                "latitude": location.latitude,
                "longitude": location.longitude,
                "accuracy": location.accuracy,
                "speed": location.speed,
                "heading": location.heading,
                "last_update_at": driver.last_location_at.isoformat() if driver.last_location_at else None,
                "age_seconds": int(age),
                "status": bus_status(age),
            }
        )
        routes[route.id] = route_payload(route)
    active_drivers = await _count_value(db, m.BusDriver, m.BusDriver.is_active.is_(True))
    tracking_drivers = await _count_value(db, m.BusDriver, m.BusDriver.tracking_active.is_(True))
    return {
        "buses": buses,
        "routes": list(routes.values()),
        "server_time": now.isoformat(),
        "counts": {
            "active_drivers": active_drivers,
            "tracking_drivers": tracking_drivers,
            "tracking_buses": len(buses),
        },
    }


@router.post("/drivers/{driver_id}/stop-tracking")
async def stop_driver_tracking(driver_id: str, user: MunicipalUser, db: DbSession):
    driver = await db.get(m.BusDriver, driver_id)
    if driver is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="راننده یافت نشد.")
    driver.tracking_active = False
    await db.commit()
    return {"ok": True, "tracking_active": False}
