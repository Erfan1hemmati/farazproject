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
from app.core.security import create_access_token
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
