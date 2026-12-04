import hashlib
import hmac
import re
import secrets
from datetime import datetime, timedelta, timezone

import jwt

from app.core.config import settings

MOBILE_RE = re.compile(r"^09\d{9}$")


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def normalize_mobile(value: str) -> str:
    s = (value or "").strip()
    s = s.replace(" ", "").replace("-", "").replace("(", "").replace(")", "")
    for fa, en in zip("۰۱۲۳۴۵۶۷۸۹", "0123456789"):
        s = s.replace(fa, en)
    for ar, en in zip("٠١٢٣٤٥٦٧٨٩", "0123456789"):
        s = s.replace(ar, en)
    if s.startswith("+98"):
        s = "0" + s[3:]
    if s.startswith("0098"):
        s = "0" + s[4:]
    if s.startswith("98") and len(s) == 12:
        s = "0" + s[2:]
    if not s.startswith("0") and len(s) == 10:
        s = "0" + s
    return s


def is_valid_mobile(value: str) -> bool:
    return bool(MOBILE_RE.match(normalize_mobile(value)))


def sha256(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def otp_hash(mobile: str, code: str) -> str:
    return hmac.new(
        settings.jwt_secret.encode("utf-8"),
        f"{mobile}:{code}".encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()


def generate_otp() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def generate_refresh_token() -> str:
    return secrets.token_urlsafe(48)


def create_access_token(user_id: str, role: str) -> tuple[str, int]:
    now = utcnow()
    expires = now + timedelta(minutes=settings.access_token_ttl_minutes)
    payload = {
        "sub": user_id,
        "role": role,
        "type": "access",
        "jti": secrets.token_urlsafe(9),
        "iat": int(now.timestamp()),
        "exp": int(expires.timestamp()),
    }
    token = jwt.encode(payload, settings.jwt_secret, algorithm=settings.jwt_algorithm)
    return token, int(settings.access_token_ttl_minutes * 60)


def create_driver_token(driver_id: str, token_version: int) -> tuple[str, int]:
    now = utcnow()
    expires = now + timedelta(minutes=settings.access_token_ttl_minutes)
    payload = {
        "sub": driver_id,
        "role": "bus_driver",
        "type": "access",
        "dv": token_version,
        "jti": secrets.token_urlsafe(9),
        "iat": int(now.timestamp()),
        "exp": int(expires.timestamp()),
    }
    token = jwt.encode(payload, settings.jwt_secret, algorithm=settings.jwt_algorithm)
    return token, int(settings.access_token_ttl_minutes * 60)


def decode_access_token(token: str) -> dict:
    return jwt.decode(token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])


def refresh_expiry() -> datetime:
    return utcnow() + timedelta(days=settings.refresh_token_ttl_days)
