# FARAZ API (FastAPI)

REST core for FARAZ: OTP auth, profiles, jobs, education, competitions,
ideation, city reports, news, municipal services, notifications, uploads and AI
orchestration.

## Setup

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env        # set DATABASE_URL
alembic upgrade head
uvicorn app.main:app --reload --port 8000
```

- Swagger: http://localhost:8000/docs
- Health: http://localhost:8000/health
- Seed (idempotent): runs at startup, or `python -m app.seed`
- Demo login: `09120000000`, OTP `123456` in dev mode
- Municipal operator: `09120000008`; administrator: `09120000009`

## Tests

```bash
.venv/bin/pytest -q
```

Tests run against a temporary SQLite database and cover auth/OTP/refresh rotation,
content flows, idea lifecycle, city report permissions, AI ownership isolation,
uploads and profile updates.

## Layout

```
app/
  core/        config, database, security, dependencies, rate limit
  routers/     auth, users, home, jobs, education, competitions,
               ideas, city, news, services, notifications, ai, uploads
  services/    AI provider abstraction, realtime bridge
  models.py    SQLAlchemy models (28 tables)
  schemas.py   Pydantic request/response schemas
  seed.py      Persian demo data
alembic/       migration environment + initial schema
app/static/    generated covers/avatars, library sample, uploads
```

## Production notes

Set `DEV_MODE=false`, a strong 32+ char `JWT_SECRET`, real SMS delivery, managed
PostgreSQL, Redis for rate limiting/realtime, remote object storage and TLS.
Never commit `.env`.
