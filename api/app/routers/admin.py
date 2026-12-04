"""Internal admin panel API.

The panel is a lightweight SPA served at /admin and talks to these endpoints with
an administrator access token. Password login exists so operators can use the
panel without going through the consumer OTP flow.
"""

from __future__ import annotations

import asyncio
from datetime import datetime, timedelta
from typing import Annotated

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import delete, func, or_, select
from sqlalchemy.orm import selectinload

from app import models as m
from app.core.config import settings
from app.core.database import utcnow
from app.core.deps import DbSession, require_roles
from app.core.security import create_access_token, normalize_mobile
from app.serializers import idea_out, job_out, user_out
from app.services.realtime import push_notification

router = APIRouter(prefix="/admin", tags=["admin"])
AdminUser = Annotated[m.User, Depends(require_roles(m.ROLE_ADMIN))]

VALID_ROLES = {m.ROLE_USER, m.ROLE_CONTENT, m.ROLE_MUNICIPAL, m.ROLE_ADMIN}


# ------------------------------------------------------------------ helpers
async def _count(db: DbSession, model, *conditions) -> int:
    query = select(func.count()).select_from(model)
    if conditions:
        query = query.where(*conditions)
    return int((await db.execute(query)).scalar_one())


def _user_dict(user: m.User) -> dict:
    return {
        "id": user.id,
        "first_name": user.first_name,
        "last_name": user.last_name,
        "full_name": f"{user.first_name} {user.last_name}".strip(),
        "mobile": user.mobile,
        "city": user.city,
        "role": user.role,
        "verified": user.verified,
        "is_active": user.is_active,
        "avatar_url": user.avatar_url,
        "created_at": user.created_at,
    }


def _report_dict(report: m.CityReport, author: m.User | None = None, timeline: list[dict] | None = None) -> dict:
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
        "author": _user_dict(author) if author else None,
        "timeline": timeline or [],
    }


def _idea_dict(idea: m.Idea, author: m.User | None) -> dict:
    data = idea_out(idea, author).model_dump()
    data["hidden"] = idea.deleted_at is not None
    return data


def _course_dict(course: m.Course) -> dict:
    lessons = [
        {
            "id": lesson.id,
            "title": lesson.title,
            "description": lesson.description,
            "video_url": lesson.video_url,
            "duration_minutes": lesson.duration_minutes,
            "is_preview": lesson.is_preview,
        }
        for lesson in (course.lessons or [])
    ]
    return {
        "id": course.id,
        "title": course.title,
        "category": course.category,
        "instructor": course.instructor,
        "instructor_bio": course.instructor_bio,
        "instructor_avatar_url": course.instructor_avatar_url,
        "duration_minutes": course.duration_minutes,
        "level": course.level,
        "rating": course.rating,
        "students_count": course.students_count,
        "cover_image_url": course.cover_image_url,
        "description": course.description,
        "objectives": list(course.objectives or []),
        "price_label": course.price_label,
        "price_toman": course.price_toman,
        "is_free": course.is_free,
        "is_active": course.is_active,
        "lessons": lessons,
        "created_at": course.created_at,
    }


def _article_dict(article: m.Article) -> dict:
    return {
        "id": article.id,
        "title": article.title,
        "summary": article.summary,
        "content": article.content,
        "category": article.category,
        "cover_image_url": article.cover_image_url,
        "author": article.author,
        "published_at": article.published_at,
        "reading_minutes": article.reading_minutes,
        "is_active": article.is_active,
    }


def _news_dict(news: m.News) -> dict:
    return {
        "id": news.id,
        "title": news.title,
        "summary": news.summary,
        "content": news.content,
        "category": news.category,
        "cover_image_url": news.cover_image_url,
        "author": news.author,
        "published_at": news.published_at,
        "reading_minutes": news.reading_minutes,
        "featured": news.featured,
        "source_name": news.source_name,
        "source_url": news.source_url,
        "is_active": news.is_active,
    }


def _source_dict(source: m.NewsSource) -> dict:
    return {
        "id": source.id,
        "name": source.name,
        "domain": source.domain,
        "is_active": source.is_active,
    }


# ------------------------------------------------------------------- auth
class AdminLoginIn(BaseModel):
    password: str = Field(min_length=1, max_length=200)


@router.post("/login")
async def admin_login(payload: AdminLoginIn, db: DbSession):
    if payload.password != settings.admin_panel_password:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="رمز عبور پنل درست نیست.")
    admin = (
        await db.execute(
            select(m.User)
            .where(m.User.role == m.ROLE_ADMIN, m.User.deleted_at.is_(None))
            .order_by(m.User.created_at.asc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if admin is None:
        admin = m.User(
            first_name="مدیر",
            last_name="فراز",
            mobile="09120000009",
            city="کرج",
            role=m.ROLE_ADMIN,
            verified=True,
        )
        db.add(admin)
        await db.commit()
        await db.refresh(admin)
    token, expires = create_access_token(admin.id, admin.role)
    return {
        "access_token": token,
        "token_type": "bearer",
        "expires_in": expires,
        "user": _user_dict(admin),
    }


@router.get("/me")
async def admin_me(admin: AdminUser):
    return _user_dict(admin)


# ------------------------------------------------------------------ stats
async def _online_snapshot(db: DbSession) -> dict:
    try:
        async with httpx.AsyncClient(timeout=3) as client:
            response = await client.get(
                f"{settings.realtime_url.rstrip('/')}/internal/online",
                headers={"X-Internal-Key": settings.realtime_internal_key},
            )
            response.raise_for_status()
            data = response.json()
            ids = list(data.get("users") or [])
            names: list[dict] = []
            if ids:
                rows = (await db.execute(select(m.User).where(m.User.id.in_(ids)))).scalars().all()
                names = [
                    {"id": u.id, "name": f"{u.first_name} {u.last_name}".strip(), "mobile": u.mobile}
                    for u in rows
                ]
            return {"connections": int(data.get("connections") or 0), "users": names}
    except Exception:
        return {"connections": 0, "users": []}


@router.get("/stats")
async def admin_stats(admin: AdminUser, db: DbSession):
    not_deleted = m.User.deleted_at.is_(None)
    totals = {
        "users": await _count(db, m.User, not_deleted),
        "active_users": await _count(db, m.User, not_deleted, m.User.is_active.is_(True)),
        "jobs": await _count(db, m.Job, m.Job.is_active.is_(True)),
        "reports": await _count(db, m.CityReport),
        "ideas": await _count(db, m.Idea, m.Idea.deleted_at.is_(None)),
        "courses": await _count(db, m.Course, m.Course.is_active.is_(True)),
        "articles": await _count(db, m.Article, m.Article.is_active.is_(True)),
        "news": await _count(db, m.News, m.News.is_active.is_(True)),
        "applications": await _count(db, m.JobApplication),
        "enrollments": await _count(db, m.CourseEnrollment),
    }
    roles = dict(
        (await db.execute(select(m.User.role, func.count()).where(not_deleted).group_by(m.User.role))).all()
    )
    report_status = dict(
        (await db.execute(select(m.CityReport.status, func.count()).group_by(m.CityReport.status))).all()
    )
    today_start = datetime.combine(utcnow().date(), datetime.min.time())
    month_start = today_start.replace(day=1)
    paid = m.CoursePayment.status == "paid"
    revenue_today = int(
        (
            await db.execute(
                select(func.coalesce(func.sum(m.CoursePayment.amount_rial), 0)).where(
                    paid, m.CoursePayment.paid_at >= today_start
                )
            )
        ).scalar_one()
    )
    revenue_month = int(
        (
            await db.execute(
                select(func.coalesce(func.sum(m.CoursePayment.amount_rial), 0)).where(
                    paid, m.CoursePayment.paid_at >= month_start
                )
            )
        ).scalar_one()
    )
    revenue_total = int(
        (
            await db.execute(
                select(func.coalesce(func.sum(m.CoursePayment.amount_rial), 0)).where(paid)
            )
        ).scalar_one()
    )

    async def series(model, date_col):
        start = utcnow().date() - timedelta(days=6)
        rows = (
            await db.execute(
                select(func.date(date_col), func.count())
                .where(date_col >= datetime.combine(start, datetime.min.time()))
                .group_by(func.date(date_col))
            )
        ).all()
        found = {str(day): int(count) for day, count in rows}
        return [
            {"date": str(start + timedelta(days=i)), "count": found.get(str(start + timedelta(days=i)), 0)}
            for i in range(7)
        ]

    recent_users = (
        await db.execute(
            select(m.User).where(not_deleted).order_by(m.User.created_at.desc()).limit(5)
        )
    ).scalars().all()
    recent_reports = (
        await db.execute(
            select(m.CityReport, m.User)
            .join(m.User, m.User.id == m.CityReport.author_id)
            .order_by(m.CityReport.created_at.desc())
            .limit(5)
        )
    ).all()
    return {
        "totals": totals,
        "payments": {
            "revenue_toman": revenue_total // 10,
            "revenue_total_toman": revenue_total // 10,
            "revenue_today_toman": revenue_today // 10,
            "revenue_month_toman": revenue_month // 10,
        },
        "roles": roles,
        "report_status": report_status,
        "signups": await series(m.User, m.User.created_at),
        "reports": await series(m.CityReport, m.CityReport.created_at),
        "online": await _online_snapshot(db),
        "recent_users": [_user_dict(u) for u in recent_users],
        "recent_reports": [_report_dict(r, u) for r, u in recent_reports],
    }


# ------------------------------------------------------------------ users
@router.get("/users")
async def list_users(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: str | None = None,
    role: str | None = None,
    active: bool | None = None,
):
    query = select(m.User).where(m.User.deleted_at.is_(None))
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.User.first_name.ilike(like),
                m.User.last_name.ilike(like),
                m.User.mobile.ilike(like),
                m.User.city.ilike(like),
            )
        )
    if role:
        query = query.where(m.User.role == role)
    if active is not None:
        query = query.where(m.User.is_active.is_(active))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.User.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return {
        "items": [_user_dict(u) for u in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


class AdminUserUpdateIn(BaseModel):
    role: str | None = None
    is_active: bool | None = None
    verified: bool | None = None


@router.patch("/users/{user_id}")
async def update_user(user_id: str, payload: AdminUserUpdateIn, admin: AdminUser, db: DbSession):
    user = await db.get(m.User, user_id)
    if user is None or user.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="کاربر یافت نشد.")
    if payload.role is not None:
        if payload.role not in VALID_ROLES:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="نقش کاربر معتبر نیست.")
        user.role = payload.role
    if payload.is_active is not None:
        user.is_active = payload.is_active
    if payload.verified is not None:
        user.verified = payload.verified
    await db.commit()
    await db.refresh(user)
    return _user_dict(user)


# ----------------------------------------------------------------- reports
@router.get("/reports")
async def list_reports(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(200, ge=1, le=300),
    status_filter: str | None = Query(None, alias="status"),
    category: str | None = None,
    search: str | None = None,
):
    query = select(m.CityReport, m.User).join(m.User, m.User.id == m.CityReport.author_id)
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
    ).all()
    return {
        "items": [_report_dict(r, u) for r, u in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


@router.get("/reports/{report_id}")
async def report_detail(report_id: str, admin: AdminUser, db: DbSession):
    report = await db.get(m.CityReport, report_id)
    if report is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="گزارش یافت نشد.")
    author = await db.get(m.User, report.author_id)
    rows = (
        await db.execute(
            select(m.ReportStatusHistory)
            .where(m.ReportStatusHistory.report_id == report_id)
            .order_by(m.ReportStatusHistory.created_at.asc())
        )
    ).scalars().all()
    timeline = [
        {"status": row.status, "note": row.note, "created_at": row.created_at} for row in rows
    ]
    return _report_dict(report, author, timeline)


class AdminReportStatusIn(BaseModel):
    status: str
    note: str = ""


REPORT_STATUSES = {"submitted", "under_review", "referred", "in_progress", "resolved"}


@router.patch("/reports/{report_id}")
async def update_report_status(
    report_id: str,
    payload: AdminReportStatusIn,
    admin: AdminUser,
    db: DbSession,
):
    if payload.status not in REPORT_STATUSES:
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
            changed_by_id=admin.id,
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


# -------------------------------------------------------------------- jobs
class AdminJobIn(BaseModel):
    title: str = Field(min_length=2, max_length=200)
    company_name: str = Field(min_length=1, max_length=160)
    company_logo_url: str | None = None
    cover_image_url: str | None = None
    category: str = ""
    location: str = ""
    employment_type: str = "تمام‌وقت"
    experience_level: str = ""
    salary: str = "توافقی"
    description: str = ""
    company_about: str = ""
    responsibilities: list[str] = []
    requirements: list[str] = []
    benefits: list[str] = []
    deadline: datetime | None = None
    remote: bool = False
    source_name: str = ""
    source_url: str | None = None
    is_active: bool = True


@router.get("/jobs")
async def list_jobs(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=300),
    search: str | None = None,
    active: bool | None = None,
):
    query = select(m.Job)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(m.Job.title.ilike(like), m.Job.company_name.ilike(like), m.Job.category.ilike(like))
        )
    if active is not None:
        query = query.where(m.Job.is_active.is_(active))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Job.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    ids = [j.id for j in rows]
    counts: dict[str, int] = {}
    if ids:
        counts = dict(
            (
                await db.execute(
                    select(m.JobApplication.job_id, func.count())
                    .where(m.JobApplication.job_id.in_(ids))
                    .group_by(m.JobApplication.job_id)
                )
            ).all()
        )
    items = []
    for job in rows:
        data = job_out(job, applicant_count=counts.get(job.id, 0)).model_dump()
        data["is_active"] = job.is_active
        items.append(data)
    return {"items": items, "total": total, "page": page, "page_size": page_size, "has_more": page * page_size < total}


@router.post("/jobs", status_code=status.HTTP_201_CREATED)
async def create_job(payload: AdminJobIn, admin: AdminUser, db: DbSession):
    job = m.Job(**payload.model_dump())
    db.add(job)
    await db.commit()
    await db.refresh(job)
    return job_out(job).model_dump()


@router.patch("/jobs/{job_id}")
async def update_job(job_id: str, payload: AdminJobIn, admin: AdminUser, db: DbSession):
    job = await db.get(m.Job, job_id)
    if job is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="فرصت شغلی یافت نشد.")
    for key, value in payload.model_dump(exclude_unset=True).items():
        setattr(job, key, value)
    await db.commit()
    await db.refresh(job)
    data = job_out(job).model_dump()
    data["is_active"] = job.is_active
    return data


@router.delete("/jobs/{job_id}")
async def delete_job(job_id: str, admin: AdminUser, db: DbSession):
    job = await db.get(m.Job, job_id)
    if job is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="فرصت شغلی یافت نشد.")
    job.is_active = False
    await db.commit()
    return {"ok": True}


# ------------------------------------------------------------------- ideas
@router.get("/ideas")
async def list_ideas(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: str | None = None,
    visibility: str = "all",
):
    query = select(m.Idea, m.User).join(m.User, m.User.id == m.Idea.author_id)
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
                m.User.first_name.ilike(like),
                m.User.last_name.ilike(like),
            )
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Idea.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).all()
    return {
        "items": [_idea_dict(i, u) for i, u in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


class AdminIdeaUpdateIn(BaseModel):
    hidden: bool | None = None
    collaboration_open: bool | None = None


@router.patch("/ideas/{idea_id}")
async def update_idea(idea_id: str, payload: AdminIdeaUpdateIn, admin: AdminUser, db: DbSession):
    idea = await db.get(m.Idea, idea_id)
    if idea is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    if payload.hidden is not None:
        idea.deleted_at = utcnow() if payload.hidden else None
    if payload.collaboration_open is not None:
        idea.collaboration_open = payload.collaboration_open
    await db.commit()
    author = await db.get(m.User, idea.author_id)
    return _idea_dict(idea, author)


# --------------------------------------------------------------- education
class AdminLessonIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    description: str = ""
    video_url: str | None = None
    duration_minutes: int = 0
    is_preview: bool = False


class AdminCourseIn(BaseModel):
    title: str = Field(min_length=2, max_length=200)
    category: str = ""
    instructor: str = ""
    instructor_bio: str = ""
    instructor_avatar_url: str | None = None
    duration_minutes: int = 0
    level: str = ""
    rating: float = 0
    students_count: int = 0
    cover_image_url: str | None = None
    description: str = ""
    objectives: list[str] = []
    price_label: str = "رایگان"
    price_toman: int = 0
    is_free: bool = True
    is_active: bool = True
    lessons: list[AdminLessonIn] | None = None


@router.get("/courses")
async def list_courses(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: str | None = None,
    active: bool | None = None,
):
    query = select(m.Course).options(selectinload(m.Course.lessons))
    if search:
        like = f"%{search.strip()}%"
        query = query.where(or_(m.Course.title.ilike(like), m.Course.instructor.ilike(like)))
    if active is not None:
        query = query.where(m.Course.is_active.is_(active))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Course.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return {
        "items": [_course_dict(c) for c in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


async def _replace_lessons(db: DbSession, course_id: str, lessons: list[AdminLessonIn]) -> None:
    await db.execute(delete(m.Lesson).where(m.Lesson.course_id == course_id))
    for index, lesson in enumerate(lessons):
        db.add(
            m.Lesson(
                course_id=course_id,
                title=lesson.title.strip(),
                description=lesson.description.strip(),
                video_url=(lesson.video_url or "").strip() or None,
                duration_minutes=max(0, lesson.duration_minutes),
                order_index=index,
                is_preview=lesson.is_preview,
            )
        )


async def _load_course(db: DbSession, course_id: str) -> m.Course:
    return (
        await db.execute(
            select(m.Course)
            .where(m.Course.id == course_id)
            .options(selectinload(m.Course.lessons))
        )
    ).scalar_one()


@router.post("/courses", status_code=status.HTTP_201_CREATED)
async def create_course(payload: AdminCourseIn, admin: AdminUser, db: DbSession):
    data = payload.model_dump(exclude={"lessons"})
    course = m.Course(**data)
    course.is_free = course.price_toman <= 0
    if course.price_toman > 0 and (not course.price_label or course.price_label == "رایگان"):
        course.price_label = f"{course.price_toman:,} تومان"
    db.add(course)
    await db.flush()
    await _replace_lessons(db, course.id, payload.lessons or [])
    await db.commit()
    return _course_dict(await _load_course(db, course.id))


@router.patch("/courses/{course_id}")
async def update_course(course_id: str, payload: AdminCourseIn, admin: AdminUser, db: DbSession):
    course = await db.get(m.Course, course_id)
    if course is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="دوره یافت نشد.")
    for key, value in payload.model_dump(exclude={"lessons"}, exclude_unset=True).items():
        setattr(course, key, value)
    if payload.price_toman is not None:
        course.is_free = course.price_toman <= 0
        if course.price_toman > 0 and (not course.price_label or course.price_label == "رایگان"):
            course.price_label = f"{course.price_toman:,} تومان"
    if payload.lessons is not None:
        await _replace_lessons(db, course_id, payload.lessons)
    await db.commit()
    return _course_dict(await _load_course(db, course_id))


@router.delete("/courses/{course_id}")
async def delete_course(course_id: str, admin: AdminUser, db: DbSession):
    course = await db.get(m.Course, course_id)
    if course is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="دوره یافت نشد.")
    course.is_active = False
    await db.commit()
    return {"ok": True}


class AdminArticleIn(BaseModel):
    title: str = Field(min_length=2, max_length=240)
    summary: str = ""
    content: str = ""
    category: str = ""
    cover_image_url: str | None = None
    author: str = ""
    reading_minutes: int = 4
    is_active: bool = True


@router.get("/articles")
async def list_articles(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: str | None = None,
):
    query = select(m.Article)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(or_(m.Article.title.ilike(like), m.Article.author.ilike(like)))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Article.published_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return {
        "items": [_article_dict(a) for a in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


@router.post("/articles", status_code=status.HTTP_201_CREATED)
async def create_article(payload: AdminArticleIn, admin: AdminUser, db: DbSession):
    article = m.Article(**payload.model_dump())
    db.add(article)
    await db.commit()
    await db.refresh(article)
    return _article_dict(article)


@router.patch("/articles/{article_id}")
async def update_article(article_id: str, payload: AdminArticleIn, admin: AdminUser, db: DbSession):
    article = await db.get(m.Article, article_id)
    if article is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="مقاله یافت نشد.")
    for key, value in payload.model_dump().items():
        setattr(article, key, value)
    await db.commit()
    await db.refresh(article)
    return _article_dict(article)


@router.delete("/articles/{article_id}")
async def delete_article(article_id: str, admin: AdminUser, db: DbSession):
    article = await db.get(m.Article, article_id)
    if article is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="مقاله یافت نشد.")
    article.is_active = False
    await db.commit()
    return {"ok": True}


# -------------------------------------------------------------------- news
class AdminNewsIn(BaseModel):
    title: str = Field(min_length=2, max_length=240)
    summary: str = ""
    content: str = ""
    category: str = ""
    cover_image_url: str | None = None
    author: str = ""
    published_at: datetime | None = None
    reading_minutes: int = 4
    featured: bool = False
    source_name: str = ""
    source_url: str | None = None
    is_active: bool = True


@router.get("/news")
async def list_news(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: str | None = None,
    active: bool | None = None,
):
    query = select(m.News)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.News.title.ilike(like),
                m.News.source_name.ilike(like),
                m.News.category.ilike(like),
            )
        )
    if active is not None:
        query = query.where(m.News.is_active.is_(active))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.News.published_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return {
        "items": [_news_dict(n) for n in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }


@router.post("/news", status_code=status.HTTP_201_CREATED)
async def create_news(payload: AdminNewsIn, admin: AdminUser, db: DbSession):
    data = payload.model_dump()
    data["published_at"] = data.get("published_at") or utcnow()
    news = m.News(**data)
    db.add(news)
    await db.commit()
    await db.refresh(news)
    return _news_dict(news)


@router.patch("/news/{news_id}")
async def update_news(news_id: str, payload: AdminNewsIn, admin: AdminUser, db: DbSession):
    news = await db.get(m.News, news_id)
    if news is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خبر یافت نشد.")
    data = payload.model_dump()
    if data.get("published_at") is None:
        data["published_at"] = news.published_at
    for key, value in data.items():
        setattr(news, key, value)
    await db.commit()
    await db.refresh(news)
    return _news_dict(news)


@router.delete("/news/{news_id}")
async def delete_news(news_id: str, admin: AdminUser, db: DbSession):
    news = await db.get(m.News, news_id)
    if news is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خبر یافت نشد.")
    news.is_active = False
    await db.commit()
    return {"ok": True}


# ----------------------------------------------------------------- sources
class AdminSourceIn(BaseModel):
    name: str = Field(min_length=2, max_length=160)
    domain: str = Field(min_length=3, max_length=200)
    is_active: bool = True


@router.get("/sources")
async def list_sources(admin: AdminUser, db: DbSession):
    rows = (
        await db.execute(select(m.NewsSource).order_by(m.NewsSource.name.asc()))
    ).scalars().all()
    return {"items": [_source_dict(s) for s in rows]}


@router.post("/sources", status_code=status.HTTP_201_CREATED)
async def create_source(payload: AdminSourceIn, admin: AdminUser, db: DbSession):
    domain = payload.domain.strip().lower()
    exists = (
        await db.execute(select(m.NewsSource).where(m.NewsSource.domain == domain))
    ).scalar_one_or_none()
    if exists is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="این دامنه قبلاً ثبت شده است.")
    source = m.NewsSource(name=payload.name.strip(), domain=domain, is_active=payload.is_active)
    db.add(source)
    await db.commit()
    await db.refresh(source)
    return _source_dict(source)


@router.patch("/sources/{source_id}")
async def update_source(source_id: str, payload: AdminSourceIn, admin: AdminUser, db: DbSession):
    source = await db.get(m.NewsSource, source_id)
    if source is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="منبع یافت نشد.")
    source.name = payload.name.strip()
    source.domain = payload.domain.strip().lower()
    source.is_active = payload.is_active
    await db.commit()
    await db.refresh(source)
    return _source_dict(source)


@router.delete("/sources/{source_id}")
async def delete_source(source_id: str, admin: AdminUser, db: DbSession):
    source = await db.get(m.NewsSource, source_id)
    if source is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="منبع یافت نشد.")
    await db.delete(source)
    await db.commit()
    return {"ok": True}


# --------------------------------------------------------------- payments
def _payment_dict(payment: m.CoursePayment, user: m.User | None, course: m.Course | None) -> dict:
    return {
        "id": payment.id,
        "status": payment.status,
        "gateway": payment.gateway,
        "amount_rial": payment.amount_rial,
        "amount_toman": payment.amount_rial // 10,
        "authority": payment.authority,
        "ref_id": payment.ref_id,
        "created_at": payment.created_at,
        "paid_at": payment.paid_at,
        "user": _user_dict(user) if user else None,
        "course": {"id": course.id, "title": course.title} if course else None,
    }


@router.get("/payments")
async def list_payments(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    status_filter: str | None = Query(None, alias="status"),
    search: str | None = None,
):
    query = (
        select(m.CoursePayment, m.User, m.Course)
        .join(m.User, m.User.id == m.CoursePayment.user_id)
        .join(m.Course, m.Course.id == m.CoursePayment.course_id)
    )
    if status_filter and status_filter != "all":
        query = query.where(m.CoursePayment.status == status_filter)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.User.first_name.ilike(like),
                m.User.last_name.ilike(like),
                m.User.mobile.ilike(like),
                m.Course.title.ilike(like),
            )
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.CoursePayment.created_at.desc())
            .offset((page - 1) * page_size)
            .limit(page_size)
        )
    ).all()
    revenue = int(
        (
            await db.execute(
                select(func.coalesce(func.sum(m.CoursePayment.amount_rial), 0)).where(
                    m.CoursePayment.status == "paid"
                )
            )
        ).scalar_one()
    )
    paid_count = int(
        (
            await db.execute(
                select(func.count()).select_from(m.CoursePayment).where(
                    m.CoursePayment.status == "paid"
                )
            )
        ).scalar_one()
    )
    pending_count = int(
        (
            await db.execute(
                select(func.count()).select_from(m.CoursePayment).where(
                    m.CoursePayment.status == "pending"
                )
            )
        ).scalar_one()
    )
    today_start = datetime.combine(utcnow().date(), datetime.min.time())
    month_start = today_start.replace(day=1)
    revenue_today = int(
        (
            await db.execute(
                select(func.coalesce(func.sum(m.CoursePayment.amount_rial), 0)).where(
                    m.CoursePayment.status == "paid",
                    m.CoursePayment.paid_at >= today_start,
                )
            )
        ).scalar_one()
    )
    revenue_month = int(
        (
            await db.execute(
                select(func.coalesce(func.sum(m.CoursePayment.amount_rial), 0)).where(
                    m.CoursePayment.status == "paid",
                    m.CoursePayment.paid_at >= month_start,
                )
            )
        ).scalar_one()
    )
    start = utcnow().date() - timedelta(days=6)
    revenue_rows = (
        await db.execute(
            select(func.date(m.CoursePayment.paid_at), func.sum(m.CoursePayment.amount_rial))
            .where(
                m.CoursePayment.status == "paid",
                m.CoursePayment.paid_at >= datetime.combine(start, datetime.min.time()),
            )
            .group_by(func.date(m.CoursePayment.paid_at))
        )
    ).all()
    revenue_found = {str(day): int(amount or 0) for day, amount in revenue_rows}
    revenue_series = [
        {"date": str(start + timedelta(days=i)), "amount_rial": revenue_found.get(str(start + timedelta(days=i)), 0)}
        for i in range(7)
    ]
    course_rows = (
        await db.execute(
            select(
                m.Course.id,
                m.Course.title,
                func.count(m.CoursePayment.id),
                func.sum(m.CoursePayment.amount_rial),
            )
            .join(m.CoursePayment, m.CoursePayment.course_id == m.Course.id)
            .where(m.CoursePayment.status == "paid")
            .group_by(m.Course.id, m.Course.title)
            .order_by(func.sum(m.CoursePayment.amount_rial).desc())
            .limit(5)
        )
    ).all()
    return {
        "items": [_payment_dict(p, u, c) for p, u, c in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
        "revenue_series": revenue_series,
        "top_courses": [
            {
                "id": course_id,
                "title": title,
                "paid_count": int(count or 0),
                "revenue_rial": int(amount or 0),
                "revenue_toman": int(amount or 0) // 10,
            }
            for course_id, title, count, amount in course_rows
        ],
        "summary": {
            "revenue_rial": revenue,
            "revenue_toman": revenue // 10,
            "revenue_today_rial": revenue_today,
            "revenue_today_toman": revenue_today // 10,
            "revenue_month_rial": revenue_month,
            "revenue_month_toman": revenue_month // 10,
            "avg_ticket_toman": (revenue // paid_count // 10) if paid_count else 0,
            "paid_count": paid_count,
            "pending_count": pending_count,
        },
    }


# ---------------------------------------------------------- notifications
class AdminBroadcastIn(BaseModel):
    title: str = Field(min_length=2, max_length=200)
    body: str = Field(min_length=1, max_length=2000)
    category: str = "system"
    audience: str = "all"
    role: str | None = None
    mobile: str | None = None


@router.post("/notifications")
async def broadcast_notification(payload: AdminBroadcastIn, admin: AdminUser, db: DbSession):
    query = select(m.User).where(m.User.deleted_at.is_(None), m.User.is_active.is_(True))
    if payload.audience == "role":
        if not payload.role or payload.role not in VALID_ROLES:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="نقش انتخابی معتبر نیست.")
        query = query.where(m.User.role == payload.role)
    elif payload.audience == "user":
        mobile = normalize_mobile(payload.mobile or "")
        if not mobile:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="شماره موبایل را وارد کن.")
        query = query.where(m.User.mobile == mobile)
    users = (await db.execute(query)).scalars().all()
    if not users:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="کاربری برای دریافت اعلان پیدا نشد.")
    for user in users:
        db.add(
            m.Notification(
                user_id=user.id,
                title=payload.title.strip(),
                body=payload.body.strip(),
                category=payload.category.strip() or "system",
            )
        )
    await db.commit()
    for user in users:
        asyncio.create_task(
            push_notification(
                user.id,
                payload.title.strip(),
                payload.body.strip(),
                payload.category.strip() or "system",
            )
        )
    return {"ok": True, "recipients": len(users)}


@router.get("/notifications")
async def list_notifications(
    admin: AdminUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
):
    query = select(m.Notification, m.User).join(m.User, m.User.id == m.Notification.user_id)
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Notification.created_at.desc())
            .offset((page - 1) * page_size)
            .limit(page_size)
        )
    ).all()
    return {
        "items": [
            {
                "id": n.id,
                "title": n.title,
                "body": n.body,
                "category": n.category,
                "read": n.read,
                "created_at": n.created_at,
                "user": _user_dict(u),
            }
            for n, u in rows
        ],
        "total": total,
        "page": page,
        "page_size": page_size,
        "has_more": page * page_size < total,
    }
