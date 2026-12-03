from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, or_, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import news_out

router = APIRouter(prefix="/news", tags=["news"])


@router.get("", response_model=s.Page[s.NewsOut])
async def list_news(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    category: str | None = None,
    search: str | None = None,
) -> s.Page[s.NewsOut]:
    query = select(m.News).where(m.News.is_active.is_(True))
    if category and category not in ("همه", ""):
        query = query.where(m.News.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(m.News.title.ilike(like), m.News.summary.ilike(like), m.News.content.ilike(like))
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.News.featured.desc(), m.News.published_at.desc())
            .offset((page - 1) * page_size)
            .limit(page_size)
        )
    ).scalars().all()
    return s.Page(
        items=[news_out(n) for n in rows],
        total=total,
        page=page,
        page_size=page_size,
        has_more=page * page_size < total,
    )


@router.get("/{news_id}", response_model=s.NewsOut)
async def get_news(news_id: str, user: CurrentUser, db: DbSession) -> s.NewsOut:
    news = await db.get(m.News, news_id)
    if news is None or not news.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="خبر یافت نشد.")
    return news_out(news)
