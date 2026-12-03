import asyncio
import secrets
import string
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession, require_roles
from app.serializers import report_out
from app.services.realtime import push_notification

router = APIRouter(prefix="/city", tags=["city"])


def _tracking_code() -> str:
    alphabet = string.ascii_uppercase + string.digits
    return "HFZ-" + "".join(secrets.choice(alphabet) for _ in range(6))


async def _timeline(db: DbSession, report_id: str) -> list[s.ReportStatusOut]:
    rows = (
        await db.execute(
            select(m.ReportStatusHistory)
            .where(m.ReportStatusHistory.report_id == report_id)
            .order_by(m.ReportStatusHistory.created_at.asc())
        )
    ).scalars().all()
    return [s.ReportStatusOut(status=r.status, note=r.note, created_at=r.created_at) for r in rows]


async def _detail(db: DbSession, report: m.CityReport, user_id: str) -> s.ReportOut:
    return report_out(
        report,
        timeline=await _timeline(db, report.id),
        is_mine=report.author_id == user_id,
    )


@router.get("/reports/mine", response_model=s.Page[s.ReportOut])
async def my_reports(user: CurrentUser, db: DbSession) -> s.Page[s.ReportOut]:
    rows = (
        await db.execute(
            select(m.CityReport)
            .where(m.CityReport.author_id == user.id)
            .order_by(m.CityReport.created_at.desc())
        )
    ).scalars().all()
    items = [await _detail(db, r, user.id) for r in rows]
    return s.Page(items=items, total=len(items), page=1, page_size=max(len(items), 1), has_more=False)


@router.get("/reports", response_model=s.Page[s.ReportOut])
async def list_reports(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(100, ge=1, le=200),
    category: str | None = None,
    status_filter: str | None = Query(None, alias="status"),
) -> s.Page[s.ReportOut]:
    query = select(m.CityReport)
    if category and category not in ("همه", ""):
        query = query.where(m.CityReport.category == category)
    if status_filter:
        query = query.where(m.CityReport.status == status_filter)
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.CityReport.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    items = [await _detail(db, r, user.id) for r in rows]
    return s.Page(items=items, total=total, page=page, page_size=page_size, has_more=page * page_size < total)


@router.post("/reports", response_model=s.ReportOut, status_code=status.HTTP_201_CREATED)
async def create_report(payload: s.ReportCreateIn, user: CurrentUser, db: DbSession) -> s.ReportOut:
    if not payload.description.strip():
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="توضیح مشکل الزامی است.")
    code = _tracking_code()
    while (await db.execute(select(m.CityReport.id).where(m.CityReport.tracking_code == code))).first():
        code = _tracking_code()
    report = m.CityReport(
        tracking_code=code,
        title=payload.title.strip() or payload.category,
        category=payload.category.strip(),
        description=payload.description.strip(),
        latitude=payload.latitude,
        longitude=payload.longitude,
        address=payload.address.strip(),
        image_urls=[u for u in payload.image_urls if u][:3],
        status="submitted",
        author_id=user.id,
    )
    db.add(report)
    await db.flush()
    db.add(
        m.ReportStatusHistory(
            report_id=report.id,
            status="submitted",
            note="گزارش در سامانه ثبت شد و در صف بررسی قرار گرفت.",
            changed_by_id=user.id,
        )
    )
    db.add(
        m.Notification(
            user_id=user.id,
            title="گزارش شهری ثبت شد",
            body=f"گزارش «{report.title}» با کد پیگیری {code} ثبت شد.",
            category="report",
        )
    )
    await db.commit()
    await db.refresh(report)
    return await _detail(db, report, user.id)


@router.get("/reports/{report_id}", response_model=s.ReportOut)
async def get_report(report_id: str, user: CurrentUser, db: DbSession) -> s.ReportOut:
    report = await db.get(m.CityReport, report_id)
    if report is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="گزارش یافت نشد.")
    return await _detail(db, report, user.id)


@router.patch(
    "/reports/{report_id}",
    response_model=s.ReportOut,
    dependencies=[Depends(require_roles(m.ROLE_MUNICIPAL, m.ROLE_ADMIN))],
)
async def update_status(
    report_id: str,
    payload: s.ReportStatusIn,
    user: CurrentUser,
    db: DbSession,
) -> s.ReportOut:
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
    await db.refresh(report)
    asyncio.create_task(
        push_notification(
            report.author_id,
            "وضعیت گزارش تو به‌روزرسانی شد",
            f"گزارش «{report.title}» ({report.tracking_code}) وضعیت جدیدی دریافت کرد.",
            "report",
        )
    )
    return await _detail(db, report, user.id)
