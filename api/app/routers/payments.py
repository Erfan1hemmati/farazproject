"""Course payments through Zarinpal."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, Query, status
from fastapi.responses import HTMLResponse
from sqlalchemy import select

from app import models as m
from app.core.database import utcnow
from app.core.deps import CurrentUser, DbSession
from app.services.zarinpal import (
    ZarinpalError,
    request_payment,
    start_pay_url,
    verify_payment,
)

router = APIRouter(prefix="/payments", tags=["payments"])


def _page(*, ok: bool, title: str, message: str, ref_id: str | None = None) -> HTMLResponse:
    color = "#16a97a" if ok else "#ef5b6e"
    icon = "✓" if ok else "!"
    ref = f"<div class='ref'>کد پیگیری: {ref_id}</div>" if ref_id else ""
    html = f"""<!doctype html>
<html lang="fa" dir="rtl">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{title} | فراز</title>
  <style>
    *{{box-sizing:border-box}}
    body{{margin:0;min-height:100vh;display:grid;place-items:center;padding:24px;
      font-family:Tahoma, sans-serif;background:linear-gradient(160deg,#eaf1ff,#f7f9ff)}}
    .card{{width:min(420px,100%);background:#fff;border:1px solid #e4eaf5;border-radius:28px;
      padding:32px 26px;text-align:center;box-shadow:0 30px 70px rgba(18,44,96,.14)}}
    .icon{{width:70px;height:70px;border-radius:50%;display:grid;place-items:center;margin:0 auto 18px;
      color:#fff;font-size:32px;font-weight:800;background:{color}}}
    h1{{margin:0 0 8px;font-size:21px;color:#152343}}
    p{{margin:0;color:#7d89a6;font-size:13px;line-height:1.9}}
    .ref{{margin-top:14px;padding:9px 12px;border-radius:12px;background:#f4f7fe;color:#152343;font-size:12px}}
    .hint{{margin-top:18px;color:#9aa3b2;font-size:11px}}
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">{icon}</div>
    <h1>{title}</h1>
    <p>{message}</p>
    {ref}
    <div class="hint">می‌توانی به اپلیکیشن فراز برگردی؛ وضعیت خرید در صفحه دوره به‌روزرسانی می‌شود.</div>
  </div>
</body>
</html>"""
    return HTMLResponse(content=html)


async def _mark_paid_and_enroll(
    db: DbSession,
    payment: m.CoursePayment,
    course: m.Course,
    user: m.User,
    ref_id: object,
) -> None:
    if payment.status == "paid":
        return
    payment.status = "paid"
    payment.ref_id = str(ref_id or "")
    payment.paid_at = utcnow()
    existing = (
        await db.execute(
            select(m.CourseEnrollment).where(
                m.CourseEnrollment.course_id == course.id,
                m.CourseEnrollment.user_id == user.id,
            )
        )
    ).scalar_one_or_none()
    if existing is None:
        db.add(m.CourseEnrollment(course_id=course.id, user_id=user.id))
        course.students_count += 1
    db.add(
        m.Notification(
            user_id=user.id,
            title="خرید دوره با موفقیت انجام شد",
            body=f"دوره «{course.title}» برای حساب تو فعال شد.",
            category="system",
        )
    )
    await db.commit()


@router.get("/zarinpal/callback", response_class=HTMLResponse)
async def zarinpal_callback(
    db: DbSession,
    authority: str = Query("", alias="Authority"),
    gateway_status: str = Query("NOK", alias="Status"),
) -> HTMLResponse:
    payment = (
        await db.execute(
            select(m.CoursePayment).where(m.CoursePayment.authority == authority)
        )
    ).scalar_one_or_none()
    if payment is None:
        return _page(ok=False, title="پرداخت پیدا نشد", message="این تراکنش در سیستم پیدا نشد.")

    if payment.status == "paid":
        return _page(
            ok=True,
            title="پرداخت قبلاً تأیید شده",
            message="این دوره برای حساب تو فعال است.",
            ref_id=payment.ref_id,
        )

    if gateway_status != "OK":
        payment.status = "failed"
        await db.commit()
        return _page(
            ok=False,
            title="پرداخت انجام نشد",
            message="پرداخت توسط کاربر لغو شد یا درگاه آن را تأیید نکرد.",
        )

    course = await db.get(m.Course, payment.course_id)
    user = await db.get(m.User, payment.user_id)
    if course is None or user is None:
        payment.status = "failed"
        await db.commit()
        return _page(ok=False, title="خطا", message="دوره یا کاربر این تراکنش پیدا نشد.")

    try:
        verified = await verify_payment(amount_rial=payment.amount_rial, authority=authority)
    except ZarinpalError as exc:
        payment.status = "failed"
        await db.commit()
        return _page(ok=False, title="تأیید پرداخت ناموفق بود", message=exc.message)

    await _mark_paid_and_enroll(db, payment, course, user, verified.get("ref_id"))
    return _page(
        ok=True,
        title="پرداخت موفق",
        message=f"دوره «{course.title}» برای حساب تو فعال شد.",
        ref_id=payment.ref_id or None,
    )


@router.post("/courses/{course_id}")
async def purchase_course(course_id: str, user: CurrentUser, db: DbSession):
    course = await db.get(m.Course, course_id)
    if course is None or not course.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="دوره یافت نشد.")
    if course.price_toman <= 0:
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST, detail="این دوره رایگان است؛ از دکمه شروع یادگیری استفاده کن."
        )
    pending = (
        await db.execute(
            select(m.CoursePayment)
            .where(
                m.CoursePayment.course_id == course.id,
                m.CoursePayment.user_id == user.id,
                m.CoursePayment.status == "pending",
                m.CoursePayment.authority.is_not(None),
            )
            .order_by(m.CoursePayment.created_at.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if pending is not None and pending.authority:
        try:
            pending_verified = await verify_payment(
                amount_rial=pending.amount_rial, authority=pending.authority
            )
        except ZarinpalError:
            pending_verified = None
        if pending_verified is not None:
            await _mark_paid_and_enroll(db, pending, course, user, pending_verified.get("ref_id"))
            return {"status": "already_enrolled", "enrolled": True, "payment_id": pending.id, "payment_url": None}

    existing = (
        await db.execute(
            select(m.CourseEnrollment).where(
                m.CourseEnrollment.course_id == course.id,
                m.CourseEnrollment.user_id == user.id,
            )
        )
    ).scalar_one_or_none()
    if existing is not None:
        return {"status": "already_enrolled", "enrolled": True, "payment_id": None, "payment_url": None}

    amount_rial = course.price_toman * 10
    payment = m.CoursePayment(
        user_id=user.id,
        course_id=course.id,
        amount_rial=amount_rial,
        status="pending",
        gateway="zarinpal",
    )
    db.add(payment)
    await db.flush()
    try:
        authority = await request_payment(
            amount_rial=amount_rial,
            description=f"خرید دوره «{course.title}» در فراز",
            mobile=user.mobile,
        )
    except ZarinpalError as exc:
        payment.status = "failed"
        await db.commit()
        message = exc.message
        if "callback" in message.lower() or "domain" in message.lower():
            message = (
                "پیکربندی درگاه پرداخت کامل نشده است: دامنه بازگشت باید با دامنه "
                "ثبت‌شده در پنل زرین‌پال یکسان باشد."
            )
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, detail=message) from exc

    payment.authority = authority
    await db.commit()
    await db.refresh(payment)
    return {
        "payment_id": payment.id,
        "status": "pending",
        "enrolled": False,
        "amount_toman": course.price_toman,
        "amount_rial": amount_rial,
        "authority": authority,
        "payment_url": start_pay_url(authority),
    }


@router.get("/{payment_id}")
async def payment_status(payment_id: str, user: CurrentUser, db: DbSession):
    payment = await db.get(m.CoursePayment, payment_id)
    if payment is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="تراکنش پیدا نشد.")
    if payment.user_id != user.id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="این تراکنش متعلق به حساب تو نیست.")
    if payment.status == "pending" and payment.authority:
        try:
            verified = await verify_payment(
                amount_rial=payment.amount_rial, authority=payment.authority
            )
        except ZarinpalError:
            verified = None
        if verified is not None:
            course = await db.get(m.Course, payment.course_id)
            if course is not None:
                await _mark_paid_and_enroll(db, payment, course, user, verified.get("ref_id"))
    enrolled = (
        await db.execute(
            select(m.CourseEnrollment.id).where(
                m.CourseEnrollment.course_id == payment.course_id,
                m.CourseEnrollment.user_id == user.id,
            )
        )
    ).first() is not None
    return {
        "payment_id": payment.id,
        "status": payment.status,
        "enrolled": enrolled,
        "amount_rial": payment.amount_rial,
        "ref_id": payment.ref_id,
        "course_id": payment.course_id,
    }
