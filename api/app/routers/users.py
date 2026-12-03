from fastapi import APIRouter, HTTPException, status
from sqlalchemy import func, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import user_out

router = APIRouter(prefix="/users", tags=["users"])


async def stats_for(db: DbSession, user_id: str) -> dict[str, int]:
    ideas = (
        await db.execute(
            select(func.count()).select_from(m.Idea).where(
                m.Idea.author_id == user_id, m.Idea.deleted_at.is_(None)
            )
        )
    ).scalar_one()
    reports = (
        await db.execute(select(func.count()).select_from(m.CityReport).where(m.CityReport.author_id == user_id))
    ).scalar_one()
    courses = (
        await db.execute(
            select(func.count()).select_from(m.CourseEnrollment).where(m.CourseEnrollment.user_id == user_id)
        )
    ).scalar_one()
    competitions = (
        await db.execute(
            select(func.count())
            .select_from(m.CompetitionRegistration)
            .where(m.CompetitionRegistration.user_id == user_id)
        )
    ).scalar_one()
    saved = (
        await db.execute(
            select(func.count()).select_from(m.SavedJob).where(m.SavedJob.user_id == user_id)
        )
    ).scalar_one()
    return {
        "ideas": int(ideas),
        "reports": int(reports),
        "courses": int(courses),
        "competitions": int(competitions),
        "saved_jobs": int(saved),
    }


@router.get("/me", response_model=s.UserOut)
async def get_me(user: CurrentUser, db: DbSession) -> s.UserOut:
    return user_out(user, await stats_for(db, user.id))


@router.patch("/me", response_model=s.UserOut)
async def update_me(payload: s.UserUpdateIn, user: CurrentUser, db: DbSession) -> s.UserOut:
    if payload.first_name is not None:
        user.first_name = payload.first_name.strip()
    if payload.last_name is not None:
        user.last_name = payload.last_name.strip()
    if payload.city is not None:
        user.city = payload.city.strip()
    if payload.interests is not None:
        user.interests = [i.strip() for i in payload.interests if i.strip()][:12]
    if payload.bio is not None:
        user.bio = payload.bio.strip()
    if payload.avatar_url is not None:
        url = payload.avatar_url.strip()
        if url and not (url.startswith("http://") or url.startswith("https://") or url.startswith("/static/")):
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="آدرس تصویر معتبر نیست.")
        user.avatar_url = url or None
    await db.commit()
    await db.refresh(user)
    return user_out(user, await stats_for(db, user.id))


@router.get("/me/activity")
async def my_activity(user: CurrentUser, db: DbSession):
    stats = await stats_for(db, user.id)
    recent_ideas = (
        await db.execute(
            select(m.Idea)
            .where(m.Idea.author_id == user.id, m.Idea.deleted_at.is_(None))
            .order_by(m.Idea.created_at.desc())
            .limit(3)
        )
    ).scalars().all()
    recent_reports = (
        await db.execute(
            select(m.CityReport)
            .where(m.CityReport.author_id == user.id)
            .order_by(m.CityReport.created_at.desc())
            .limit(3)
        )
    ).scalars().all()
    return {
        "stats": stats,
        "recent_ideas": [{"id": i.id, "title": i.title, "created_at": i.created_at} for i in recent_ideas],
        "recent_reports": [
            {"id": r.id, "title": r.title, "status": r.status, "created_at": r.created_at}
            for r in recent_reports
        ],
    }
