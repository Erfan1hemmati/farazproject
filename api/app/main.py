import asyncio
import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.core.config import settings
from app.core.database import SessionLocal, init_db
from app.core.rate_limit import RateLimitMiddleware
from app.routers import (
    admin,
    ai,
    auth,
    bus,
    city,
    driver,
    competitions,
    education,
    home,
    ideas,
    jobs,
    municipal,
    news,
    notifications,
    payments,
    services,
    uploads,
    users,
)
from app.seed import seed
from app.services.bus_simulation import simulate_buses_loop
from app.services.job_ingest import refresh_jobs
from app.services.news_ingest import refresh_news

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    Path(settings.upload_dir).mkdir(parents=True, exist_ok=True)
    Path(settings.static_dir).mkdir(parents=True, exist_ok=True)
    if settings.auto_create_tables:
        await init_db()
    if settings.seed_on_startup:
        async with SessionLocal() as db:
            await seed(db)

    async def _news_refresh_loop() -> None:
        await asyncio.sleep(6)
        while True:
            try:
                async with SessionLocal() as db:
                    await refresh_news(db)
            except Exception as exc:  # noqa: BLE001
                logger.warning("periodic news refresh failed: %s", exc)
            await asyncio.sleep(1800)

    async def _jobs_refresh_loop() -> None:
        await asyncio.sleep(10)
        while True:
            try:
                async with SessionLocal() as db:
                    await refresh_jobs(db)
            except Exception as exc:  # noqa: BLE001
                logger.warning("periodic job refresh failed: %s", exc)
            await asyncio.sleep(3600)

    news_task = asyncio.create_task(_news_refresh_loop())
    jobs_task = asyncio.create_task(_jobs_refresh_loop())
    simulation_task = (
        asyncio.create_task(simulate_buses_loop())
        if settings.demo_bus_simulation
        else None
    )
    try:
        yield
    finally:
        for task in (news_task, jobs_task, simulation_task):
            if task is None:
                continue
            task.cancel()
            try:
                await task
            except asyncio.CancelledError:
                pass


app = FastAPI(
    title=settings.app_name,
    version="1.0.0",
    description=(
        "بک‌اند فراز: احراز هویت پیامکی، فرصت‌های شغلی، آموزش، مسابقات، ایده‌پردازی، "
        "گزارش‌های شهری، اخبار، خدمات و دستیار هوشمند."
    ),
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.add_middleware(RateLimitMiddleware)

Path(settings.static_dir).mkdir(parents=True, exist_ok=True)
app.mount("/static", StaticFiles(directory=settings.static_dir), name="static")
admin_dir = Path(settings.static_dir) / "admin"
admin_dir.mkdir(parents=True, exist_ok=True)
app.mount("/admin", StaticFiles(directory=str(admin_dir), html=True), name="admin")
municipal_dir = Path(settings.static_dir) / "municipal"
municipal_dir.mkdir(parents=True, exist_ok=True)
app.mount("/municipal", StaticFiles(directory=str(municipal_dir), html=True), name="municipal")

api = settings.api_prefix
for router in (
    auth.router,
    users.router,
    home.router,
    jobs.router,
    education.router,
    competitions.router,
    ideas.router,
    city.router,
    news.router,
    services.router,
    notifications.router,
    ai.router,
    uploads.router,
    admin.router,
    municipal.router,
    bus.router,
    driver.router,
    payments.router,
):
    app.include_router(router, prefix=api)


@app.get("/health", tags=["meta"])
async def health() -> dict:
    return {"status": "ok", "service": "faraz-api", "version": app.version}


@app.get("/", tags=["meta"])
async def root() -> dict:
    return {
        "name": "FARAZ API",
        "docs": "/docs",
        "api": api,
        "message": "از اندیشه تا آینده، با توان مردم",
    }
