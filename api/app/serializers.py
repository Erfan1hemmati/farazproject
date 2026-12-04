"""Centralised mapping from ORM entities to API schemas."""

from app import models as m
from app import schemas as s


def user_out(user: m.User, stats: dict[str, int] | None = None) -> s.UserOut:
    return s.UserOut(
        id=user.id,
        first_name=user.first_name,
        last_name=user.last_name,
        mobile=user.mobile,
        city=user.city,
        avatar_url=user.avatar_url,
        role=user.role,
        verified=user.verified,
        interests=list(user.interests or []),
        bio=user.bio,
        stats=stats or {},
        created_at=user.created_at,
    )


def job_out(
    job: m.Job,
    *,
    saved: bool = False,
    applied: bool = False,
    applicant_count: int = 0,
) -> s.JobOut:
    return s.JobOut(
        id=job.id,
        title=job.title,
        company_name=job.company_name,
        company_logo_url=job.company_logo_url,
        cover_image_url=job.cover_image_url,
        category=job.category,
        location=job.location,
        employment_type=job.employment_type,
        experience_level=job.experience_level,
        salary=job.salary,
        description=job.description,
        company_about=job.company_about,
        responsibilities=list(job.responsibilities or []),
        requirements=list(job.requirements or []),
        benefits=list(job.benefits or []),
        deadline=job.deadline,
        created_at=job.created_at,
        remote=job.remote,
        source_name=job.source_name,
        source_url=job.source_url,
        is_external=bool(job.source_url),
        is_saved=saved,
        has_applied=applied,
        applicant_count=applicant_count,
    )


def course_out(course: m.Course, *, enrolled: bool = False, progress: int = 0) -> s.CourseOut:
    return s.CourseOut(
        id=course.id,
        title=course.title,
        category=course.category,
        instructor=course.instructor,
        instructor_bio=course.instructor_bio,
        instructor_avatar_url=course.instructor_avatar_url,
        duration_minutes=course.duration_minutes,
        level=course.level,
        rating=course.rating,
        students_count=course.students_count,
        cover_image_url=course.cover_image_url,
        description=course.description,
        objectives=list(course.objectives or []),
        price_label=course.price_label,
        price_toman=course.price_toman,
        is_free=course.is_free,
        lessons=[s.LessonOut.model_validate(lesson) for lesson in (course.lessons or [])],
        enrolled=enrolled,
        progress=progress,
    )


def competition_out(
    comp: m.Competition, *, registered: bool = False, registration_count: int = 0
) -> s.CompetitionOut:
    return s.CompetitionOut(
        id=comp.id,
        title=comp.title,
        organizer=comp.organizer,
        prize=comp.prize,
        deadline=comp.deadline,
        participation_type=comp.participation_type,
        status=comp.status,
        category=comp.category,
        cover_image_url=comp.cover_image_url,
        description=comp.description,
        rules=list(comp.rules or []),
        requirements=list(comp.requirements or []),
        timeline=list(comp.timeline or []),
        rewards=list(comp.rewards or []),
        registered=registered,
        registration_count=registration_count,
    )


def idea_out(
    idea: m.Idea,
    author: m.User | None,
    *,
    liked: bool = False,
    saved: bool = False,
    comments: list[s.IdeaCommentOut] | None = None,
) -> s.IdeaOut:
    return s.IdeaOut(
        id=idea.id,
        title=idea.title,
        summary=idea.summary,
        description=idea.description,
        problem=idea.problem,
        solution=idea.solution,
        impact=idea.impact,
        resources=idea.resources,
        category=idea.category,
        city=idea.city,
        cover_image_url=idea.cover_image_url,
        author=s.IdeaAuthorOut(
            id=author.id if author else idea.author_id,
            name=f"{author.first_name} {author.last_name}".strip() if author else "کاربر فراز",
            avatar_url=author.avatar_url if author else None,
            city=author.city if author else "",
        ),
        like_count=idea.like_count,
        comment_count=idea.comment_count,
        liked=liked,
        saved=saved,
        collaboration_open=idea.collaboration_open,
        created_at=idea.created_at,
        comments=comments or [],
    )


def report_out(
    report: m.CityReport,
    *,
    timeline: list[s.ReportStatusOut] | None = None,
    is_mine: bool = False,
) -> s.ReportOut:
    return s.ReportOut(
        id=report.id,
        tracking_code=report.tracking_code,
        title=report.title,
        category=report.category,
        description=report.description,
        latitude=report.latitude,
        longitude=report.longitude,
        address=report.address,
        image_urls=list(report.image_urls or []),
        status=report.status,
        created_at=report.created_at,
        updated_at=report.updated_at,
        timeline=timeline or [],
        is_mine=is_mine,
    )


def news_out(news: m.News) -> s.NewsOut:
    return s.NewsOut(
        id=news.id,
        title=news.title,
        summary=news.summary,
        content=news.content,
        category=news.category,
        cover_image_url=news.cover_image_url,
        author=news.author,
        published_at=news.published_at,
        reading_minutes=news.reading_minutes,
        featured=news.featured,
        source_name=news.source_name,
        source_url=news.source_url,
    )


def notification_out(n: m.Notification) -> s.NotificationOut:
    return s.NotificationOut(
        id=n.id,
        title=n.title,
        body=n.body,
        category=n.category,
        read=n.read,
        created_at=n.created_at,
    )


def conversation_out(convo: m.AiConversation, with_messages: bool = True) -> s.ConversationOut:
    return s.ConversationOut(
        id=convo.id,
        title=convo.title,
        created_at=convo.created_at,
        updated_at=convo.updated_at,
        messages=[s.ChatMessageOut.model_validate(msg) for msg in (convo.messages or [])]
        if with_messages
        else [],
    )
