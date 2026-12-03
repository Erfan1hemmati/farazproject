from fastapi import APIRouter
from sqlalchemy import func, select
from sqlalchemy.orm import selectinload

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.routers.jobs import _flags as job_flags
from app.serializers import competition_out, course_out, idea_out, job_out, news_out

router = APIRouter(prefix="/home", tags=["home"])


@router.get("/feed", response_model=s.HomeFeedOut)
async def feed(user: CurrentUser, db: DbSession) -> s.HomeFeedOut:
    jobs = (
        await db.execute(
            select(m.Job).where(m.Job.is_active.is_(True)).order_by(m.Job.created_at.desc()).limit(5)
        )
    ).scalars().all()
    saved, applied, counts = await job_flags(db, user.id, [j.id for j in jobs])
    featured_jobs = [
        job_out(j, saved=j.id in saved, applied=j.id in applied, applicant_count=counts.get(j.id, 0))
        for j in jobs
    ]

    comp = (
        await db.execute(
            select(m.Competition)
            .where(m.Competition.is_active.is_(True))
            .order_by(m.Competition.deadline.asc().nullslast())
            .limit(1)
        )
    ).scalar_one_or_none()
    featured_comp = None
    if comp is not None:
        registered = (
            await db.execute(
                select(m.CompetitionRegistration.id).where(
                    m.CompetitionRegistration.competition_id == comp.id,
                    m.CompetitionRegistration.user_id == user.id,
                )
            )
        ).first() is not None
        reg_count = int(
            (
                await db.execute(
                    select(func.count())
                    .select_from(m.CompetitionRegistration)
                    .where(m.CompetitionRegistration.competition_id == comp.id)
                )
            ).scalar_one()
        )
        featured_comp = competition_out(comp, registered=registered, registration_count=reg_count)

    news_rows = (
        await db.execute(
            select(m.News)
            .where(m.News.is_active.is_(True))
            .order_by(m.News.featured.desc(), m.News.published_at.desc())
            .limit(3)
        )
    ).scalars().all()

    courses = (
        await db.execute(
            select(m.Course)
            .where(m.Course.is_active.is_(True))
            .options(selectinload(m.Course.lessons))
            .order_by(m.Course.created_at.desc())
            .limit(3)
        )
    ).scalars().unique().all()
    enrollments = (
        await db.execute(
            select(m.CourseEnrollment.course_id, m.CourseEnrollment.progress).where(
                m.CourseEnrollment.user_id == user.id
            )
        )
    ).all()
    enrolled_map = {row[0]: int(row[1]) for row in enrollments}
    featured_courses = [
        course_out(c, enrolled=c.id in enrolled_map, progress=enrolled_map.get(c.id, 0)) for c in courses
    ]

    ideas = (
        await db.execute(select(m.Idea).where(m.Idea.deleted_at.is_(None)).order_by(m.Idea.created_at.desc()).limit(3))
    ).scalars().all()
    author_ids = list({i.author_id for i in ideas})
    authors = {}
    if author_ids:
        found = (await db.execute(select(m.User).where(m.User.id.in_(author_ids)))).scalars().all()
        authors = {a.id: a for a in found}
    liked_ids = set(
        (
            await db.execute(
                select(m.IdeaLike.idea_id).where(
                    m.IdeaLike.user_id == user.id,
                    m.IdeaLike.idea_id.in_([i.id for i in ideas] or [""]),
                )
            )
        ).scalars().all()
    )
    featured_ideas = [
        idea_out(i, authors.get(i.author_id), liked=i.id in liked_ids) for i in ideas
    ]

    unread = int(
        (
            await db.execute(
                select(func.count())
                .select_from(m.Notification)
                .where(m.Notification.user_id == user.id, m.Notification.read.is_(False))
            )
        ).scalar_one()
    )

    return s.HomeFeedOut(
        featured_jobs=featured_jobs,
        featured_competition=featured_comp,
        latest_news=[news_out(n) for n in news_rows],
        featured_courses=featured_courses,
        featured_ideas=featured_ideas,
        unread_notifications=unread,
    )
