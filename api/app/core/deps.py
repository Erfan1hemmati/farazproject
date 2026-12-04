from typing import Annotated

import jwt
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import decode_access_token
from app.models import BusDriver, User

bearer = HTTPBearer(auto_error=False)


async def get_current_user(
    request: Request,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    db: Annotated[AsyncSession, Depends(get_db)],
) -> User:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="برای انجام این کار باید وارد شوی.")
    try:
        payload = decode_access_token(credentials.credentials)
    except jwt.ExpiredSignatureError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="نشست شما منقضی شده است.")
    except jwt.PyJWTError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="توکن دسترسی معتبر نیست.")
    if payload.get("type") != "access":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="نوع توکن معتبر نیست.")
    user = await db.get(User, payload.get("sub"))
    if user is None or not user.is_active or user.deleted_at is not None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="حساب کاربری در دسترس نیست.")
    request.state.user = user
    return user


def require_roles(*roles: str):
    async def _guard(user: Annotated[User, Depends(get_current_user)]) -> User:
        if user.role not in roles:
            raise HTTPException(status.HTTP_403_FORBIDDEN, detail="دسترسی به این بخش مجاز نیست.")
        return user

    return _guard


async def get_current_driver(
    request: Request,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    db: Annotated[AsyncSession, Depends(get_db)],
) -> BusDriver:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="برای ورود راننده باید احراز هویت شوی.")
    try:
        payload = decode_access_token(credentials.credentials)
    except jwt.ExpiredSignatureError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="نشست راننده منقضی شده است.")
    except jwt.PyJWTError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="توکن راننده معتبر نیست.")
    if payload.get("type") != "access" or payload.get("role") != "bus_driver":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="این توکن مخصوص راننده نیست.")
    driver = await db.get(BusDriver, payload.get("sub"))
    if driver is None or not driver.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="حساب راننده در دسترس نیست.")
    if int(payload.get("dv", -1)) != driver.token_version:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="نشست راننده باطل شده است.")
    request.state.driver = driver
    return driver


CurrentUser = Annotated[User, Depends(get_current_user)]
CurrentDriver = Annotated[BusDriver, Depends(get_current_driver)]
DbSession = Annotated[AsyncSession, Depends(get_db)]
