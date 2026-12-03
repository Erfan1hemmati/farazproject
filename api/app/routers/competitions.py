import asyncio

from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import competition_out
from app.services.realtime import push_notification

router = APIRouter(prefix="/competitions", tags=["competitions"])


async def _flags(db: DbSession, user_id: str, ids: list[str]) -> tuple[set[str], dict[str, int]]:
    if not ids:
        return set(), {}
    registered = (
        await db.execute(
            select(m.CompetitionRegistration.competition_id).where(
                m.CompetitionRegistration.user_id == user_id,
                m.CompetitionRegistration.competition_id.in_(ids),
            )
        )
    ).scalars().all()
    rows = (
        await db.execute(
            select(m.CompetitionRegistration.competition_id, func.count())
            .where(m.CompetitionRegistration.competition_id.in_(ids))
            .group_by(m.CompetitionRegistration.competition_id)
        )
    ).all()
    return set(registered), {r[0]: int(r[1]) for r in rows}


@router.get("", response_model=s.Page[s.CompetitionOut])
async def list_competitions(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    category: str | None = None,
    mine: bool = False,
) -> s.Page[s.CompetitionOut]:
    query = select(m.Competition).where(m.Competition.is_active.is_(True))
    if mine:
        query = query.join(
            m.CompetitionRegistration, m.CompetitionRegistration.competition_id == m.Competition.id
        ).where(m.CompetitionRegistration.user_id == user.id)
    if category and category not in ("همه", ""):
        query = query.where(m.Competition.category == category)
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Competition.deadline.asc().nullslast())
            .offset((page - 1) * page_size)
            .limit(page_size)
        )
    ).scalars().unique().all()
    registered, counts = await _flags(db, user.id, [c.id for c in rows])
    items = [
        competition_out(c, registered=c.id in registered, registration_count=counts.get(c.id, 0))
        for c in rows
    ]
    return s.Page(items=items, total=total, page=page, page_size=page_size, has_more=page * page_size < total)


@router.get("/{competition_id}", response_model=s.CompetitionOut)
async def get_competition(competition_id: str, user: CurrentUser, db: DbSession) -> s.CompetitionOut:
    comp = await db.get(m.Competition, competition_id)
    if comp is None or not comp.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="مسابقه یافت نشد.")
    registered, counts = await _flags(db, user.id, [comp.id])
    return competition_out(comp, registered=comp.id in registered, registration_count=counts.get(comp.id, 0))


@router.post("/{competition_id}/register", response_model=s.OkOut)
async def register(competition_id: str, user: CurrentUser, db: DbSession) -> s.OkOut:
    comp = await db.get(m.Competition, competition_id)
    if comp is None or not comp.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="مسابقه یافت نشد.")
    if comp.status == "closed":
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="ثبت‌نام این مسابقه بسته شده است.")
    existing = (
        await db.execute(
            select(m.CompetitionRegistration).where(
                m.CompetitionRegistration.competition_id == competition_id,
                m.CompetitionRegistration.user_id == user.id,
            )
        )
    ).scalar_one_or_none()
    if existing is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="قبلاً در این مسابقه ثبت‌نام کرده‌ای.")
    db.add(m.CompetitionRegistration(competition_id=competition_id, user_id=user.id))
    db.add(
        m.Notification(
            user_id=user.id,
            title="ثبت‌نام در مسابقه انجام شد",
            body=f"ثبت‌نام تو در «{comp.title}» با موفقیت انجام شد.",
            category="competition",
        )
    )
    await db.commit()
    asyncio.create_task(push_notification(user.id, 'ثبت‌نام در مسابقه انجام شد', f'ثبت‌نام تو در «{comp.title}» انجام شد.', 'competition'))
    return s.OkOut(message="ثبت‌نام در مسابقه انجام شد.")
