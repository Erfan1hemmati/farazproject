import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

os.environ["DATABASE_URL"] = "sqlite+aiosqlite:///./test_hamafza.db"
os.environ["SEED_ON_STARTUP"] = "false"
os.environ["AUTO_CREATE_TABLES"] = "false"
os.environ["DEV_MODE"] = "true"
os.environ["AI_API_KEY"] = ""
os.environ["SMSIR_API_KEY"] = ""
os.environ["SMSIR_TEMPLATE_ID"] = "261257"
os.environ["JWT_SECRET"] = "test-secret-hamafza-with-enough-length-32"
os.environ["REALTIME_URL"] = ""

import pytest
import pytest_asyncio
from httpx import ASGITransport, AsyncClient
from sqlalchemy import select

from app.core.database import SessionLocal, engine, init_db
from app.core.security import create_access_token
from app.main import app
from app.models import User
from app.seed import seed

_initialized = False


@pytest_asyncio.fixture
async def client():
    global _initialized
    if not _initialized:
        db_path = Path("test_hamafza.db")
        if db_path.exists():
            db_path.unlink()
        await init_db()
        async with SessionLocal() as db:
            await seed(db)
        _initialized = True
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as c:
        yield c


async def token_for(mobile: str) -> str:
    async with SessionLocal() as db:
        user = (await db.execute(select(User).where(User.mobile == mobile))).scalar_one()
    token, _ = create_access_token(user.id, user.role)
    return token


@pytest_asyncio.fixture
async def demo_token() -> str:
    return await token_for("09120000000")


@pytest_asyncio.fixture
async def municipal_token() -> str:
    return await token_for("09120000008")


def auth(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}
