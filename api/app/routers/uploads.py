import secrets
from pathlib import Path

from fastapi import APIRouter, File, HTTPException, UploadFile, status
from starlette.concurrency import run_in_threadpool

from app import schemas as s
from app.core.config import settings
from app.core.deps import CurrentUser

router = APIRouter(tags=["uploads"])

ALLOWED = {
    "image/jpeg": (".jpg", lambda b: b[:3] == b"\xff\xd8\xff"),
    "image/png": (".png", lambda b: b[:8] == b"\x89PNG\r\n\x1a\n"),
    "image/webp": (".webp", lambda b: b[:4] == b"RIFF" and b[8:12] == b"WEBP"),
}


@router.post("/uploads", response_model=s.UploadOut)
async def upload_image(user: CurrentUser, file: UploadFile = File(...)) -> s.UploadOut:
    content_type = (file.content_type or "").lower()
    if content_type not in ALLOWED:
        raise HTTPException(
            status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="فقط تصویر با فرمت JPG، PNG یا WebP قابل بارگذاری است.",
        )
    max_bytes = settings.max_upload_mb * 1024 * 1024
    data = await file.read(max_bytes + 1)
    if len(data) == 0:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="فایل خالی است.")
    if len(data) > max_bytes:
        raise HTTPException(
            status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"حجم فایل باید کمتر از {settings.max_upload_mb} مگابایت باشد.",
        )
    suffix, magic_ok = ALLOWED[content_type]
    if not magic_ok(data):
        raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, detail="محتوای فایل با فرمت تصویر مطابقت ندارد.")

    directory = Path(settings.upload_dir)
    await run_in_threadpool(directory.mkdir, parents=True, exist_ok=True)
    filename = f"{secrets.token_hex(16)}{suffix}"
    target = directory / filename
    await run_in_threadpool(target.write_bytes, data)
    return s.UploadOut(url=f"/static/uploads/{filename}")
