from fastapi import APIRouter, HTTPException, status
from sqlalchemy import func, select, update

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import notification_out

router = APIRouter(prefix="/notifications", tags=["notifications"])


@router.get("", response_model=s.Page[s.NotificationOut])
async def list_notifications(user: CurrentUser, db: DbSession) -> s.Page[s.NotificationOut]:
    rows = (
        await db.execute(
            select(m.Notification)
            .where(m.Notification.user_id == user.id)
            .order_by(m.Notification.created_at.desc())
            .limit(100)
        )
    ).scalars().all()
    items = [notification_out(n) for n in rows]
    return s.Page(items=items, total=len(items), page=1, page_size=max(len(items), 1), has_more=False)


@router.post("/read-all", response_model=s.OkOut)
async def mark_all_read(user: CurrentUser, db: DbSession) -> s.OkOut:
    await db.execute(
        update(m.Notification)
        .where(m.Notification.user_id == user.id, m.Notification.read.is_(False))
        .values(read=True)
    )
    await db.commit()
    return s.OkOut(message="همه اعلان‌ها خوانده شدند.")


@router.patch("/{notification_id}/read", response_model=s.OkOut)
async def mark_read(notification_id: str, user: CurrentUser, db: DbSession) -> s.OkOut:
    notification = await db.get(m.Notification, notification_id)
    if notification is None or notification.user_id != user.id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="اعلان یافت نشد.")
    notification.read = True
    await db.commit()
    return s.OkOut()
