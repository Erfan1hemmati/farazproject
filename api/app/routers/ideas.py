import asyncio

from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, or_, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import idea_out
from app.services.realtime import push_notification

router = APIRouter(prefix="/ideas", tags=["ideas"])


async def _comments(db: DbSession, idea_id: str) -> list[s.IdeaCommentOut]:
    rows = (
        await db.execute(
            select(m.IdeaComment, m.User)
            .join(m.User, m.User.id == m.IdeaComment.user_id)
            .where(m.IdeaComment.idea_id == idea_id)
            .order_by(m.IdeaComment.created_at.asc())
        )
    ).all()
    return [
        s.IdeaCommentOut(
            id=comment.id,
            author_name=f"{author.first_name} {author.last_name}".strip(),
            author_avatar_url=author.avatar_url,
            content=comment.content,
            created_at=comment.created_at,
        )
        for comment, author in rows
    ]


async def _flags(db: DbSession, user_id: str, ids: list[str]) -> tuple[set[str], set[str]]:
    if not ids:
        return set(), set()
    liked = (
        await db.execute(
            select(m.IdeaLike.idea_id).where(m.IdeaLike.user_id == user_id, m.IdeaLike.idea_id.in_(ids))
        )
    ).scalars().all()
    saved = (
        await db.execute(
            select(m.IdeaBookmark.idea_id).where(
                m.IdeaBookmark.user_id == user_id, m.IdeaBookmark.idea_id.in_(ids)
            )
        )
    ).scalars().all()
    return set(liked), set(saved)


async def _one(db: DbSession, idea_id: str, user_id: str) -> s.IdeaOut:
    idea = await db.get(m.Idea, idea_id)
    if idea is None or idea.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    author = await db.get(m.User, idea.author_id)
    liked, saved = await _flags(db, user_id, [idea.id])
    return idea_out(
        idea,
        author,
        liked=idea.id in liked,
        saved=idea.id in saved,
        comments=await _comments(db, idea.id),
    )


@router.get("", response_model=s.Page[s.IdeaOut])
async def list_ideas(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(10, ge=1, le=50),
    search: str | None = None,
    category: str | None = None,
    sort: str = "newest",
    mine: bool = False,
) -> s.Page[s.IdeaOut]:
    query = select(m.Idea).where(m.Idea.deleted_at.is_(None))
    if mine:
        query = query.where(m.Idea.author_id == user.id)
    if category and category not in ("همه", ""):
        query = query.where(m.Idea.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(
                m.Idea.title.ilike(like),
                m.Idea.summary.ilike(like),
                m.Idea.description.ilike(like),
                m.Idea.problem.ilike(like),
            )
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    order = m.Idea.like_count.desc() if sort == "popular" else m.Idea.created_at.desc()
    rows = (
        await db.execute(query.order_by(order).offset((page - 1) * page_size).limit(page_size))
    ).scalars().all()
    author_ids = list({i.author_id for i in rows})
    authors = {}
    if author_ids:
        found = (await db.execute(select(m.User).where(m.User.id.in_(author_ids)))).scalars().all()
        authors = {a.id: a for a in found}
    liked, saved = await _flags(db, user.id, [i.id for i in rows])
    items = [
        idea_out(i, authors.get(i.author_id), liked=i.id in liked, saved=i.id in saved) for i in rows
    ]
    return s.Page(items=items, total=total, page=page, page_size=page_size, has_more=page * page_size < total)


@router.post("", response_model=s.IdeaOut, status_code=status.HTTP_201_CREATED)
async def create_idea(payload: s.IdeaCreateIn, user: CurrentUser, db: DbSession) -> s.IdeaOut:
    images = [u for u in payload.image_urls if u][:3]
    cover = payload.cover_image_url or (images[0] if images else None)
    idea = m.Idea(
        title=payload.title.strip(),
        summary=payload.summary.strip(),
        description=payload.description.strip() or payload.summary.strip(),
        problem=payload.problem.strip(),
        solution=payload.solution.strip(),
        impact=payload.impact.strip(),
        resources=payload.resources.strip(),
        category=payload.category.strip() or "فناوری",
        city=payload.city.strip(),
        cover_image_url=cover,
        image_urls=images,
        author_id=user.id,
        collaboration_open=payload.collaboration_open,
    )
    db.add(idea)
    await db.flush()
    db.add(
        m.Notification(
            user_id=user.id,
            title="ایده تو منتشر شد",
            body=f"ایده «{idea.title}» با موفقیت ثبت شد.",
            category="idea",
        )
    )
    await db.commit()
    await db.refresh(idea)
    return await _one(db, idea.id, user.id)


@router.get("/{idea_id}", response_model=s.IdeaOut)
async def get_idea(idea_id: str, user: CurrentUser, db: DbSession) -> s.IdeaOut:
    return await _one(db, idea_id, user.id)


@router.patch("/{idea_id}", response_model=s.IdeaOut)
async def update_idea(idea_id: str, payload: s.IdeaUpdateIn, user: CurrentUser, db: DbSession) -> s.IdeaOut:
    idea = await db.get(m.Idea, idea_id)
    if idea is None or idea.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    if idea.author_id != user.id and user.role not in (m.ROLE_ADMIN,):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="فقط صاحب ایده می‌تواند آن را ویرایش کند.")
    for field in ("title", "summary", "problem", "solution", "impact", "resources", "category"):
        value = getattr(payload, field)
        if value is not None:
            setattr(idea, field, value.strip())
    if payload.collaboration_open is not None:
        idea.collaboration_open = payload.collaboration_open
    await db.commit()
    await db.refresh(idea)
    return await _one(db, idea.id, user.id)


@router.post("/{idea_id}/like", response_model=s.ToggleOut)
async def toggle_like(idea_id: str, user: CurrentUser, db: DbSession) -> s.ToggleOut:
    idea = await db.get(m.Idea, idea_id)
    if idea is None or idea.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    existing = (
        await db.execute(
            select(m.IdeaLike).where(m.IdeaLike.idea_id == idea_id, m.IdeaLike.user_id == user.id)
        )
    ).scalar_one_or_none()
    if existing is not None:
        await db.delete(existing)
        idea.like_count = max(0, idea.like_count - 1)
        await db.commit()
        return s.ToggleOut(liked=False)
    db.add(m.IdeaLike(idea_id=idea_id, user_id=user.id))
    idea.like_count += 1
    if idea.author_id != user.id:
        db.add(
            m.Notification(
                user_id=idea.author_id,
                title="ایده تو لایک شد",
                body=f"«{idea.title}» یک لایک جدید دریافت کرد.",
                category="idea",
            )
        )
    await db.commit()
    return s.ToggleOut(liked=True)


@router.post("/{idea_id}/bookmark", response_model=s.ToggleOut)
async def toggle_bookmark(idea_id: str, user: CurrentUser, db: DbSession) -> s.ToggleOut:
    idea = await db.get(m.Idea, idea_id)
    if idea is None or idea.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    existing = (
        await db.execute(
            select(m.IdeaBookmark).where(
                m.IdeaBookmark.idea_id == idea_id, m.IdeaBookmark.user_id == user.id
            )
        )
    ).scalar_one_or_none()
    if existing is not None:
        await db.delete(existing)
        await db.commit()
        return s.ToggleOut(saved=False)
    db.add(m.IdeaBookmark(idea_id=idea_id, user_id=user.id))
    await db.commit()
    return s.ToggleOut(saved=True)


@router.post("/{idea_id}/comments", response_model=s.IdeaCommentOut)
async def add_comment(idea_id: str, payload: s.CommentIn, user: CurrentUser, db: DbSession) -> s.IdeaCommentOut:
    idea = await db.get(m.Idea, idea_id)
    if idea is None or idea.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    comment = m.IdeaComment(idea_id=idea_id, user_id=user.id, content=payload.content.strip())
    db.add(comment)
    idea.comment_count += 1
    if idea.author_id != user.id:
        db.add(
            m.Notification(
                user_id=idea.author_id,
                title="نظر جدید روی ایده تو",
                body=f"«{idea.title}» یک نظر جدید دریافت کرد.",
                category="idea",
            )
        )
    await db.commit()
    if idea.author_id != user.id:
        asyncio.create_task(push_notification(idea.author_id, 'نظر جدید روی ایده تو', f'«{idea.title}» یک نظر جدید دریافت کرد.', 'idea'))
    await db.refresh(comment)
    return s.IdeaCommentOut(
        id=comment.id,
        author_name=f"{user.first_name} {user.last_name}".strip(),
        author_avatar_url=user.avatar_url,
        content=comment.content,
        created_at=comment.created_at,
    )


@router.post("/{idea_id}/collaborate", response_model=s.OkOut)
async def collaborate(
    idea_id: str, payload: s.CollaborateIn, user: CurrentUser, db: DbSession
) -> s.OkOut:
    idea = await db.get(m.Idea, idea_id)
    if idea is None or idea.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="ایده یافت نشد.")
    if idea.author_id == user.id:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="نمی‌توانی برای ایده خودت درخواست همکاری بفرستی.")
    if not idea.collaboration_open:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="این ایده در حال حاضر همکاری نمی‌پذیرد.")
    db.add(
        m.CollaborationRequest(idea_id=idea_id, user_id=user.id, message=payload.message.strip())
    )
    db.add(
        m.Notification(
            user_id=idea.author_id,
            title="درخواست همکاری جدید",
            body=f"یک کاربر برای همکاری روی «{idea.title}» پیام فرستاد.",
            category="idea",
        )
    )
    await db.commit()
    return s.OkOut(message="درخواست همکاری ارسال شد.")
