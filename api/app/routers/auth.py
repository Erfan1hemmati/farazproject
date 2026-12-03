import logging
from datetime import timedelta

from fastapi import APIRouter, HTTPException, status
from fastapi.responses import JSONResponse
from sqlalchemy import select

from app import models as m
from app import schemas as s
from app.core.config import settings
from app.core.database import as_utc
from app.core.deps import CurrentUser, DbSession
from app.core.security import (
    create_access_token,
    generate_otp,
    generate_refresh_token,
    is_valid_mobile,
    normalize_mobile,
    otp_hash,
    refresh_expiry,
    sha256,
    utcnow,
)
from app.routers.users import stats_for
from app.serializers import user_out
from app.services.sms import SmsError, mask_mobile, send_verify_code

router = APIRouter(prefix="/auth", tags=["auth"])
logger = logging.getLogger(__name__)


async def _issue_tokens(db: DbSession, user: m.User) -> s.AuthOut:
    access, expires_in = create_access_token(user.id, user.role)
    raw_refresh = generate_refresh_token()
    db.add(
        m.RefreshToken(
            user_id=user.id,
            token_hash=sha256(raw_refresh),
            expires_at=refresh_expiry(),
        )
    )
    await db.commit()
    return s.AuthOut(
        access_token=access,
        refresh_token=raw_refresh,
        expires_in=expires_in,
        user=user_out(user, await stats_for(db, user.id)),
    )


async def _check_cooldown(db: DbSession, mobile: str, purpose: str) -> None:
    threshold = utcnow() - timedelta(seconds=settings.otp_resend_seconds)
    latest = (
        await db.execute(
            select(m.OtpCode)
            .where(m.OtpCode.mobile == mobile, m.OtpCode.purpose == purpose)
            .order_by(m.OtpCode.created_at.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if latest and latest.created_at and as_utc(latest.created_at) > threshold:
        raise HTTPException(
            status.HTTP_429_TOO_MANY_REQUESTS,
            detail="کد تأیید به‌تازگی ارسال شده است. کمی بعد دوباره تلاش کن.",
        )


async def _deliver_otp(mobile: str, code: str) -> str | None:
    """Send the OTP by SMS.ir when configured.

    Returns the code only for the clearly-labelled local development fallback.
    Raises a safe error when production delivery is unavailable; it never fakes
    a successful delivery.
    """
    if (settings.smsir_api_key or "").strip():
        try:
            await send_verify_code(mobile, code)
        except SmsError as exc:
            logger.warning("OTP delivery failed for %s: %s", mask_mobile(mobile), exc)
            raise HTTPException(
                status.HTTP_502_BAD_GATEWAY,
                detail="ارسال پیامک تأیید ناموفق بود. لطفاً دوباره تلاش کن.",
            ) from exc
        return None
    if settings.is_dev:
        logger.warning("DEV SMS FALLBACK used for %s", mask_mobile(mobile))
        return code
    raise HTTPException(
        status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="سرویس پیامک هنوز پیکربندی نشده است. با پشتیبانی تماس بگیر.",
    )


@router.post("/send-otp", response_model=s.OtpOut)
async def send_otp(payload: s.SendOtpIn, db: DbSession) -> s.OtpOut:
    mobile = normalize_mobile(payload.mobile)
    if not is_valid_mobile(mobile):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="شماره موبایل معتبر نیست.")
    user = (await db.execute(select(m.User).where(m.User.mobile == mobile))).scalar_one_or_none()
    if payload.purpose == "register" and user is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="این شماره قبلاً ثبت‌نام کرده است. وارد شو.")
    if payload.purpose == "login" and user is None:
        # Do not spend an SMS on a number that has no account. The app routes
        # the user to registration, where the profile is collected first.
        return s.OtpOut(
            mobile=mobile,
            expires_in=settings.otp_ttl_seconds,
            is_new_user=True,
            dev_code=None,
        )
    await _check_cooldown(db, mobile, payload.purpose)
    code = generate_otp()
    dev_code = await _deliver_otp(mobile, code)
    db.add(
        m.OtpCode(
            mobile=mobile,
            code_hash=otp_hash(mobile, code),
            purpose=payload.purpose,
            expires_at=utcnow() + timedelta(seconds=settings.otp_ttl_seconds),
        )
    )
    await db.commit()
    return s.OtpOut(
        mobile=mobile,
        expires_in=settings.otp_ttl_seconds,
        is_new_user=user is None,
        dev_code=dev_code,
    )


@router.post("/register", response_model=s.OtpOut)
async def start_registration(payload: s.RegisterStartIn, db: DbSession) -> s.OtpOut:
    mobile = normalize_mobile(payload.mobile)
    if not is_valid_mobile(mobile):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="شماره موبایل معتبر نیست.")
    existing = (await db.execute(select(m.User).where(m.User.mobile == mobile))).scalar_one_or_none()
    if existing is not None:
        raise HTTPException(status.HTTP_409_CONFLICT, detail="این شماره قبلاً ثبت‌نام کرده است. وارد شو.")
    await _check_cooldown(db, mobile, "register")
    code = generate_otp()
    dev_code = await _deliver_otp(mobile, code)
    db.add(
        m.OtpCode(
            mobile=mobile,
            code_hash=otp_hash(mobile, code),
            purpose="register",
            expires_at=utcnow() + timedelta(seconds=settings.otp_ttl_seconds),
        )
    )
    await db.commit()
    return s.OtpOut(
        mobile=mobile,
        expires_in=settings.otp_ttl_seconds,
        is_new_user=True,
        dev_code=dev_code,
    )


@router.post("/verify-otp")
async def verify_otp(payload: s.VerifyOtpIn, db: DbSession):
    mobile = normalize_mobile(payload.mobile)
    otp = (
        await db.execute(
            select(m.OtpCode)
            .where(
                m.OtpCode.mobile == mobile,
                m.OtpCode.purpose == payload.purpose,
                m.OtpCode.consumed.is_(False),
            )
            .order_by(m.OtpCode.created_at.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    if otp is None or as_utc(otp.expires_at) < utcnow():
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="کد تأیید منقضی یا نامعتبر است. دوباره درخواست بده.")
    if otp.attempts >= settings.otp_max_attempts:
        otp.consumed = True
        await db.commit()
        raise HTTPException(
            status.HTTP_429_TOO_MANY_REQUESTS,
            detail="تعداد تلاش‌های ناموفق زیاد است. کد جدید درخواست بده.",
        )

    provided = payload.code.strip()
    is_valid = otp_hash(mobile, provided) == otp.code_hash
    if not is_valid and settings.is_dev and provided == settings.dev_otp_code:
        is_valid = True
    if not is_valid:
        otp.attempts += 1
        await db.commit()
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="کد تأیید اشتباه است.")

    otp.consumed = True
    user = (await db.execute(select(m.User).where(m.User.mobile == mobile))).scalar_one_or_none()

    if payload.purpose == "register":
        if user is not None:
            await db.commit()
            raise HTTPException(status.HTTP_409_CONFLICT, detail="این شماره قبلاً ثبت‌نام کرده است. وارد شو.")
        profile = payload.profile
        if profile is None:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="اطلاعات پروفایل ارسال نشده است.")
        user = m.User(
            first_name=profile.first_name.strip(),
            last_name=profile.last_name.strip(),
            mobile=mobile,
            city=profile.city.strip(),
            interests=profile.interests[:12],
            avatar_url="/static/avatars/avatar-1.png",
            verified=True,
        )
        db.add(user)
        await db.flush()
        db.add(
            m.Notification(
                user_id=user.id,
                title="به فراز خوش آمدی!",
                body="حساب کاربری تو ساخته شد. برای شروع، فرصت‌ها و ایده‌ها را کاوش کن.",
                category="system",
            )
        )
    else:
        if user is None:
            await db.commit()
            return JSONResponse(
                status_code=404,
                content={
                    "detail": "حسابی با این شماره پیدا نشد. لطفاً ثبت‌نام کن.",
                    "code": "user_not_found",
                },
            )
        if not user.is_active:
            raise HTTPException(status.HTTP_403_FORBIDDEN, detail="این حساب غیرفعال است.")

    await db.commit()
    await db.refresh(user)
    return await _issue_tokens(db, user)


@router.post("/refresh", response_model=s.AuthOut)
async def refresh(payload: s.RefreshIn, db: DbSession) -> s.AuthOut:
    record = (
        await db.execute(
            select(m.RefreshToken).where(m.RefreshToken.token_hash == sha256(payload.refresh_token))
        )
    ).scalar_one_or_none()
    if record is None or record.revoked or as_utc(record.expires_at) < utcnow():
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="توکن تازه‌سازی معتبر نیست. دوباره وارد شو.")
    user = await db.get(m.User, record.user_id)
    if user is None or not user.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="حساب کاربری در دسترس نیست.")
    record.revoked = True
    await db.commit()
    return await _issue_tokens(db, user)


@router.post("/logout", response_model=s.OkOut)
async def logout(payload: s.LogoutIn, user: CurrentUser, db: DbSession) -> s.OkOut:
    if payload.refresh_token:
        record = (
            await db.execute(
                select(m.RefreshToken).where(
                    m.RefreshToken.token_hash == sha256(payload.refresh_token),
                    m.RefreshToken.user_id == user.id,
                )
            )
        ).scalar_one_or_none()
        if record is not None:
            record.revoked = True
            await db.commit()
    return s.OkOut(message="از حساب خارج شدی.")
