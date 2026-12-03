import asyncio
import secrets
import string

from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, or_, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.services.realtime import push_notification

router = APIRouter(prefix="/services", tags=["services"])


def _tracking_code() -> str:
    alphabet = string.ascii_uppercase + string.digits
    return "SRV-" + "".join(secrets.choice(alphabet) for _ in range(6))


@router.get("", response_model=s.Page[s.ServiceOut])
async def list_services(
    user: CurrentUser,
    db: DbSession,
    category: str | None = None,
    search: str | None = None,
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=100),
) -> s.Page[s.ServiceOut]:
    query = select(m.MunicipalService).where(m.MunicipalService.is_active.is_(True))
    if category and category not in ("همه", ""):
        query = query.where(m.MunicipalService.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.MunicipalService.name.ilike(like),
                m.MunicipalService.description.ilike(like),
            )
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.MunicipalService.name).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return s.Page(
        items=[s.ServiceOut.model_validate(x) for x in rows],
        total=total,
        page=page,
        page_size=page_size,
        has_more=page * page_size < total,
    )


@router.get("/{service_id}", response_model=s.ServiceOut)
async def get_service(service_id: str, user: CurrentUser, db: DbSession) -> s.ServiceOut:
    service = await db.get(m.MunicipalService, service_id)
    if service is None or not service.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خدمت یافت نشد.")
    return s.ServiceOut.model_validate(service)


@router.post("/{service_id}/request", response_model=s.ServiceRequestOut)
async def request_service(
    service_id: str, payload: s.ServiceRequestIn, user: CurrentUser, db: DbSession
) -> s.ServiceRequestOut:
    service = await db.get(m.MunicipalService, service_id)
    if service is None or not service.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خدمت یافت نشد.")
    code = _tracking_code()
    while (await db.execute(select(m.ServiceRequest.id).where(m.ServiceRequest.tracking_code == code))).first():
        code = _tracking_code()
    db.add(
        m.ServiceRequest(
            service_id=service_id,
            user_id=user.id,
            tracking_code=code,
            note=payload.note.strip(),
        )
    )
    db.add(
        m.Notification(
            user_id=user.id,
            title="درخواست خدمت ثبت شد",
            body=f"درخواست «{service.name}» با کد {code} ثبت شد و در صف بررسی است.",
            category="service",
        )
    )
    await db.commit()
    asyncio.create_task(push_notification(user.id, 'درخواست خدمت ثبت شد', f'درخواست «{service.name}» با کد {code} ثبت شد.', 'service'))
    return s.ServiceRequestOut(tracking_code=code)
