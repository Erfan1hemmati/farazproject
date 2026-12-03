import asyncio

from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, or_, select

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import job_out
from app.services.realtime import push_notification

router = APIRouter(prefix="/jobs", tags=["jobs"])


async def _flags(db: DbSession, user_id: str, job_ids: list[str]) -> tuple[set[str], set[str], dict[str, int]]:
    if not job_ids:
        return set(), set(), {}
    saved = (
        await db.execute(
            select(m.SavedJob.job_id).where(
                m.SavedJob.user_id == user_id, m.SavedJob.job_id.in_(job_ids)
            )
        )
    ).scalars().all()
    applied = (
        await db.execute(
            select(m.JobApplication.job_id).where(
                m.JobApplication.user_id == user_id, m.JobApplication.job_id.in_(job_ids)
            )
        )
    ).scalars().all()
    counts_rows = (
        await db.execute(
            select(m.JobApplication.job_id, func.count())
            .where(m.JobApplication.job_id.in_(job_ids))
            .group_by(m.JobApplication.job_id)
        )
    ).all()
    return set(saved), set(applied), {row[0]: int(row[1]) for row in counts_rows}


@router.get("/bookmarks", response_model=s.Page[s.JobOut])
async def bookmarked_jobs(user: CurrentUser, db: DbSession) -> s.Page[s.JobOut]:
    rows = (
        await db.execute(
            select(m.Job)
            .join(m.SavedJob, m.SavedJob.job_id == m.Job.id)
            .where(m.SavedJob.user_id == user.id, m.Job.is_active.is_(True))
            .order_by(m.SavedJob.created_at.desc())
        )
    ).scalars().all()
    ids = [j.id for j in rows]
    saved, applied, counts = await _flags(db, user.id, ids)
    items = [
        job_out(j, saved=j.id in saved, applied=j.id in applied, applicant_count=counts.get(j.id, 0))
        for j in rows
    ]
    return s.Page(items=items, total=len(items), page=1, page_size=max(len(items), 1), has_more=False)


@router.get("", response_model=s.Page[s.JobOut])
async def list_jobs(
    user: CurrentUser,
    db: DbSession,
    page: int = Query(1, ge=1),
    page_size: int = Query(10, ge=1, le=50),
    search: str | None = None,
    category: str | None = None,
) -> s.Page[s.JobOut]:
    query = select(m.Job).where(m.Job.is_active.is_(True))
    if category and category not in ("همه", ""):
        if category == "دورکاری":
            query = query.where(
                or_(m.Job.remote.is_(True), m.Job.location == "دورکاری", m.Job.category == "دورکاری")
            )
        else:
            query = query.where(m.Job.category == category)
    if search:
        like = f"%{search.strip()}%"
        query = query.where(
            or_(m.Job.title.ilike(like), m.Job.company_name.ilike(like), m.Job.description.ilike(like))
        )
    total = int((await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one())
    rows = (
        await db.execute(
            query.order_by(m.Job.created_at.desc())
            .offset((page - 1) * page_size)
            .limit(page_size)
        )
    ).scalars().all()
    ids = [j.id for j in rows]
    saved, applied, counts = await _flags(db, user.id, ids)
    items = [
        job_out(j, saved=j.id in saved, applied=j.id in applied, applicant_count=counts.get(j.id, 0))
        for j in rows
    ]
    return s.Page(
        items=items,
        total=total,
        page=page,
        page_size=page_size,
        has_more=page * page_size < total,
    )


@router.get("/{job_id}", response_model=s.JobOut)
async def get_job(job_id: str, user: CurrentUser, db: DbSession) -> s.JobOut:
    job = await db.get(m.Job, job_id)
    if job is None or not job.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="فرصت شغلی یافت نشد.")
    saved, applied, counts = await _flags(db, user.id, [job.id])
    return job_out(job, saved=job.id in saved, applied=job.id in applied, applicant_count=counts.get(job.id, 0))


@router.post("/{job_id}/apply", response_model=s.OkOut)
async def apply_job(job_id: str, payload: s.ApplyIn, user: CurrentUser, db: DbSession) -> s.OkOut:
    job = await db.get(m.Job, job_id)
    if job is None or not job.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="فرصت شغلی یافت نشد.")
    if job.source_url:
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST,
            detail="برای این فرصت، درخواست را در سایت منبع اصلی ثبت کن.",
        )
    existing = (
        await db.execute(
            select(m.JobApplication).where(
                m.JobApplication.job_id == job_id, m.JobApplication.user_id == user.id
            )
        )
    ).scalar_one_or_none()
    if existing is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="قبلاً برای این فرصت درخواست فرستاده‌ای.")
    db.add(
        m.JobApplication(
            job_id=job_id,
            user_id=user.id,
            cover_letter=payload.cover_letter.strip(),
        )
    )
    db.add(
        m.Notification(
            user_id=user.id,
            title="درخواست همکاری ارسال شد",
            body=f"درخواست تو برای «{job.title}» در {job.company_name} ثبت شد.",
            category="job",
        )
    )
    await db.commit()
    asyncio.create_task(push_notification(user.id, 'درخواست همکاری ارسال شد', f'درخواست تو برای «{job.title}» در {job.company_name} ثبت شد.', 'job'))
    return s.OkOut(message="درخواست همکاری با موفقیت ارسال شد.")


@router.post("/{job_id}/bookmark", response_model=s.ToggleOut)
async def toggle_bookmark(job_id: str, user: CurrentUser, db: DbSession) -> s.ToggleOut:
    job = await db.get(m.Job, job_id)
    if job is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="فرصت شغلی یافت نشد.")
    existing = (
        await db.execute(
            select(m.SavedJob).where(m.SavedJob.job_id == job_id, m.SavedJob.user_id == user.id)
        )
    ).scalar_one_or_none()
    if existing is not None:
        await db.delete(existing)
        await db.commit()
        return s.ToggleOut(saved=False, message="از ذخیره‌ها حذف شد.")
    db.add(m.SavedJob(job_id=job_id, user_id=user.id))
    await db.commit()
    return s.ToggleOut(saved=True, message="فرصت ذخیره شد.")
