from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import selectinload

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import course_out

router = APIRouter(tags=["education"])


async def _enrollment_map(db: DbSession, user_id: str) -> dict[str, int]:
    rows = (
        await db.execute(
            select(m.CourseEnrollment.course_id, m.CourseEnrollment.progress).where(
                m.CourseEnrollment.user_id == user_id
            )
        )
    ).all()
    return {row[0]: int(row[1]) for row in rows}


@router.get("/courses", response_model=s.Page[s.CourseOut])
async def list_courses(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    search: str | None = None,
    category: str | None = None,
    mine: bool = False,
) -> s.Page[s.CourseOut]:
    query = select(m.Course).where(m.Course.is_active.is_(True)).options(selectinload(m.Course.lessons))
    if mine:
        query = query.join(m.CourseEnrollment, m.CourseEnrollment.course_id == m.Course.id).where(
            m.CourseEnrollment.user_id == user.id
        )
    if category and category not in ("همه", ""):
        query = query.where(m.Course.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(or_(m.Course.title.ilike(like), m.Course.instructor.ilike(like)))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Course.created_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().unique().all()
    enrolled = await _enrollment_map(db, user.id)
    items = [course_out(c, enrolled=c.id in enrolled, progress=enrolled.get(c.id, 0)) for c in rows]
    return s.Page(items=items, total=total, page=page, page_size=page_size, has_more=page * page_size < total)


@router.get("/courses/{course_id}", response_model=s.CourseOut)
async def get_course(course_id: str, user: CurrentUser, db: DbSession) -> s.CourseOut:
    course = (
        await db.execute(
            select(m.Course).where(m.Course.id == course_id).options(selectinload(m.Course.lessons))
        )
    ).scalar_one_or_none()
    if course is None or not course.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="دوره یافت نشد.")
    enrolled = await _enrollment_map(db, user.id)
    return course_out(course, enrolled=course.id in enrolled, progress=enrolled.get(course.id, 0))


@router.post("/courses/{course_id}/enroll", response_model=s.OkOut)
async def enroll(course_id: str, user: CurrentUser, db: DbSession) -> s.OkOut:
    course = await db.get(m.Course, course_id)
    if course is None or not course.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="دوره یافت نشد.")
    existing = (
        await db.execute(
            select(m.CourseEnrollment).where(
                m.CourseEnrollment.course_id == course_id, m.CourseEnrollment.user_id == user.id
            )
        )
    ).scalar_one_or_none()
    if existing is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="قبلاً در این دوره ثبت‌نام کرده‌ای.")
    if course.price_toman > 0:
        raise HTTPException(
            status.HTTP_402_PAYMENT_REQUIRED,
            detail="این دوره پولی است؛ برای ثبت‌نام باید پرداخت را از درگاه زرین‌پال انجام دهی.",
        )
    db.add(m.CourseEnrollment(course_id=course_id, user_id=user.id))
    course.students_count += 1
    db.add(
        m.Notification(
            user_id=user.id,
            title="ثبت‌نام در دوره انجام شد",
            body=f"مسیر یادگیری «{course.title}» شروع شد. موفق باشی!",
            category="system",
        )
    )
    await db.commit()
    return s.OkOut(message="ثبت‌نام در دوره انجام شد.")


@router.get("/articles", response_model=s.Page[s.ArticleOut])
async def list_articles(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    search: str | None = None,
    category: str | None = None,
) -> s.Page[s.ArticleOut]:
    query = select(m.Article).where(m.Article.is_active.is_(True))
    if category and category not in ("همه", ""):
        query = query.where(m.Article.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(m.Article.title.ilike(like), m.Article.summary.ilike(like), m.Article.content.ilike(like))
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Article.published_at.desc()).offset((page - 1) * page_size).limit(page_size)
        )
    ).scalars().all()
    return s.Page(
        items=[s.ArticleOut.model_validate(a) for a in rows],
        total=total,
        page=page,
        page_size=page_size,
        has_more=page * page_size < total,
    )


@router.get("/articles/{article_id}", response_model=s.ArticleOut)
async def get_article(article_id: str, user: CurrentUser, db: DbSession) -> s.ArticleOut:
    article = await db.get(m.Article, article_id)
    if article is None or not article.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="مقاله یافت نشد.")
    return s.ArticleOut.model_validate(article)


@router.get("/videos", response_model=s.Page[s.VideoOut])
async def list_videos(
    user: CurrentUser,
    db: DbSession,
    search: str | None = None,
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=50),
) -> s.Page[s.VideoOut]:
    query = select(m.Video)
    if search:
        query = query.where(m.Video.title.ilike(f"%{search.strip()}%"))
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(query.order_by(m.Video.title).offset((page - 1) * page_size).limit(page_size))
    ).scalars().all()
    return s.Page(
        items=[s.VideoOut.model_validate(v) for v in rows],
        total=total,
        page=page,
        page_size=page_size,
        has_more=page * page_size < total,
    )


@router.get("/education/library", response_model=s.Page[s.LibraryOut])
async def list_library(user: CurrentUser, db: DbSession) -> s.Page[s.LibraryOut]:
    rows = (await db.execute(select(m.LibraryItem).order_by(m.LibraryItem.title))).scalars().all()
    items = [s.LibraryOut.model_validate(i) for i in rows]
    return s.Page(items=items, total=len(items), page=1, page_size=max(len(items), 1), has_more=False)
