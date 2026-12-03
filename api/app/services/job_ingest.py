"""Alborz job aggregation from Jobinja and JobVision.

Only Alborz-province positions are kept. Company logos and branded cover images
are mirrored locally; the app always links back to the original job page for the
full description and application.
"""

from __future__ import annotations

import asyncio
import hashlib
import html
import json
import logging
import re
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import urlparse

import httpx
from bs4 import BeautifulSoup
from sqlalchemy import select, update

from app.core.config import settings
from app.core.database import SessionLocal
from app.models import Job

logger = logging.getLogger(__name__)

JOBVISION_LIST = "https://candidateapi.jobvision.ir/api/v1/JobPost/List"
JOBVISION_DETAIL = "https://candidateapi.jobvision.ir/api/v1/JobPost/Detail"
JOBINJA_LIST = "https://jobinja.ir/jobs"
JOBINJA_FILTER = "filters[locations][0]=البرز"
SOURCE_JOBVISION = "جاب‌ویژن"
SOURCE_JOBINJA = "جابینجا"

ALBORZ_CITIES = [
    "کرج", "فردیس", "کمال‌شهر", "کمال شهر", "مهرشهر", "محمدشهر", "ماهدشت",
    "گرمدره", "گلسار", "اشتهارد", "نظرآباد", "هشتگرد", "مهستان", "چهارباغ",
    "طالقان", "آسارا", "تنکمان", "کوهسار",
]
OTHER_PROVINCES = [
    "تهران", "قزوین", "مازندران", "مرکزی", "زنجان", "گیلان", "سمنان", "قم",
    "اصفهان", "خراسان", "فارس", "آذربایجان", "کردستان", "کرمانشاه", "همدان",
    "لرستان", "خوزستان", "بوشهر", "هرمزگان", "سیستان", "یزد", "کرمان",
    "گلستان", "اردبیل", "ایلام", "چهارمحال", "کهگیلویه", "البرز جنوبی",
]
CATEGORY_RULES: list[tuple[str, list[str]]] = [
    ("فناوری", [
        "برنامه‌نویس", "برنامه نویس", "نرم‌افزار", "توسعه‌دهنده", "توسعه دهنده",
        "داده", "شبکه", "آی‌تی", "آی تی", "it", "کامپیوتر", "هوش مصنوعی",
        "فرانت", "بک‌اند", "بک اند", "دواپس", "devops", "وب", "اپلیکیشن",
        "پایتون", "جاوا", "فلاتر", "دیتابیس", "sql", "امنیت اطلاعات",
    ]),
    ("مهندسی", [
        "مهندس", "مکانیک", "برق", "عمران", "معماری", "صنایع", "کنترل",
        "الکترونیک", "تاسیسات", "تأسیسات", "هوافضا", "مواد", "متالورژی",
    ]),
    ("فروش و بازاریابی", [
        "فروش", "بازاریابی", "بازاریاب", "ویزیتور", "مشتری", "تبلیغات",
        "مارکتینگ", "تجارت", "صندوق‌دار", "صندوق دار",
    ]),
    ("مدیریت", ["مدیر", "مدیریت", "سرپرست", "رئیس", "مدیرعامل", "مدیر عامل"]),
    ("طراحی", [
        "طراح", "گرافیک", "ui", "ux", "محصول", "انیمیشن", "مالتی‌مدیا",
        "artist", "آرتیست", "game artist", "بازی‌ساز", "بازی ساز",
    ]),
    ("مالی و اداری", [
        "حسابدار", "حسابداری", "مالی", "اداری", "منشی", "دفتر", "حقوق",
        "دستمزد", "خرید", "تدارکات", "بایگانی", "کارشناس اداری",
    ]),
    ("پشتیبانی و خدمات", [
        "پشتیبانی", "خدمات", "کارگر ساده", "نیروی خدماتی", "پذیرش",
        "کال سنتر", "امور مشتریان", "خدماتی",
    ]),
    ("تولید و صنعت", [
        "تولید", "صنعتی", "کارگر ماهر", "تکنسین", "جوشکار", "اپراتور",
        "مونتاژ", "کیفیت", "نگهداری", "تعمیرکار", "انبار",
    ]),
    ("آموزش", ["آموزش", "مدرس", "معلم", "مربی", "دانشگاه", "آموزشی"]),
    ("سلامت", [
        "سلامت", "پزشک", "پرستار", "دارو", "بیمارستان", "آزمایشگاه",
        "درمان", "بهداشت", "داروسازی", "بیوشیمی", "شیمی",
    ]),
]

_IMAGE_DIR = Path(settings.static_dir) / "jobs" / "logos"
_UA = {
    "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/131 Safari/537.36",
    "Accept-Language": "fa-IR,fa;q=0.9,en;q=0.8",
}
_refresh_lock = asyncio.Lock()


def _hash(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def _trunc(value, limit: int) -> str:
    text = "" if value is None else str(value).strip()
    return text[:limit]


def _clean_html(value: str, *, max_len: int = 6000) -> str:
    if not value:
        return ""
    soup = BeautifulSoup(value, "html.parser")
    for br in soup.find_all("br"):
        br.replace_with("\n")
    for p in soup.find_all(["p", "div", "li"]):
        p.append("\n")
    text = soup.get_text(" ", strip=True)
    text = html.unescape(text)
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n\s*\n+", "\n", text)
    text = text.strip()
    return text[:max_len]


def _classify(title: str, description: str, hints: list[str] | None = None) -> str:
    title_l = title.lower()
    hints_text = " ".join(hints or []).lower()
    desc = (description or "")[:1200].lower()
    for category, keys in CATEGORY_RULES:
        if any(k.lower() in title_l for k in keys):
            return category
    for category, keys in CATEGORY_RULES:
        if any(k.lower() in hints_text for k in keys):
            return category
    for category, keys in CATEGORY_RULES:
        if any(k.lower() in desc for k in keys):
            return category
    return "سایر"


def _employment_label(value: str) -> str:
    text = re.sub(r"\s+", " ", value or "").strip()
    if "پاره" in text:
        return "پاره‌وقت"
    if "پروژه" in text:
        return "پروژه‌ای"
    if "کارآموز" in text:
        return "کارآموزی"
    if "دورکار" in text:
        return "دورکاری"
    if "تمام" in text:
        return "تمام‌وقت"
    return "تمام‌وقت"


def _is_alborz_location(location: str) -> bool:
    text = location.strip()
    if not text:
        return False
    if "دورکاری" in text:
        return True
    if any(city in text for city in ALBORZ_CITIES):
        return True
    if any(province in text for province in OTHER_PROVINCES):
        return False
    return "البرز" in text


def _iso(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        return datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(timezone.utc)
    except ValueError:
        return None


def _salary_label(salary, fallback: str = "توافقی") -> str:
    if isinstance(salary, dict):
        title = salary.get("titleFa") or salary.get("title")
        if title:
            return str(title)
        minimum = salary.get("min")
        maximum = salary.get("max")
        if minimum or maximum:
            return f"{minimum or '—'} تا {maximum or '—'} میلیون تومان"
    if isinstance(salary, (int, float)) and salary > 0:
        return f"{int(salary):,} تومان"
    if isinstance(salary, str) and salary.strip():
        return salary.strip()
    return fallback


def _strip_query(url: str) -> str:
    parsed = urlparse(url)
    return f"{parsed.scheme}://{parsed.netloc}{parsed.path}"


async def _download_image(client: httpx.AsyncClient, url: str | None, key: str) -> str | None:
    if not url or "default-companyLogo" in url:
        return None
    _IMAGE_DIR.mkdir(parents=True, exist_ok=True)
    existing = list(_IMAGE_DIR.glob(f"{key[:24]}.*"))
    if existing:
        return f"/static/jobs/logos/{existing[0].name}"
    try:
        response = await client.get(url, timeout=20)
        if response.status_code != 200:
            return None
        content_type = response.headers.get("content-type", "").split(";")[0]
        suffix = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp"}.get(content_type)
        if suffix is None or not content_type.startswith("image/"):
            return None
        if len(response.content) > 3 * 1024 * 1024:
            return None
        path = _IMAGE_DIR / f"{key[:24]}{suffix}"
        path.write_bytes(response.content)
        return f"/static/jobs/logos/{path.name}"
    except Exception as exc:  # noqa: BLE001
        logger.debug("job logo download failed: %s", exc)
        return None


def _fallback_cover(key: str) -> str:
    index = 1 + (int(_hash(key)[:8], 16) % 6)
    return f"/static/covers/job-{index}.jpg"


async def _jv_detail(client: httpx.AsyncClient, job_id: int, semaphore: asyncio.Semaphore) -> dict | None:
    async with semaphore:
        try:
            response = await client.get(JOBVISION_DETAIL, params={"jobPostId": job_id})
            response.raise_for_status()
            data = response.json()
            if not data.get("isSuccess") or not isinstance(data.get("data"), dict):
                return None
            return data["data"]
        except Exception as exc:  # noqa: BLE001
            logger.warning("JobVision detail failed (%s): %s", job_id, exc)
            return None


async def _fetch_jobvision(client: httpx.AsyncClient, detail_semaphore: asyncio.Semaphore) -> list[dict]:
    items: dict[int, dict] = {}
    for page in range(1, 3):
        try:
            response = await client.post(
                JOBVISION_LIST,
                json={
                    "pageSize": 30,
                    "requestedPage": page,
                    "locationWrapper": "all-cities-of-alborz",
                    "sortBy": 1,
                    "searchId": None,
                },
            )
            response.raise_for_status()
            data = response.json().get("data", {})
            for item in data.get("jobPosts", []):
                items[int(item["id"])] = item
            if len(data.get("jobPosts", [])) < 30:
                break
        except Exception as exc:  # noqa: BLE001
            logger.warning("JobVision list failed (page %s): %s", page, exc)
            break

    details = await asyncio.gather(
        *[_jv_detail(client, job_id, detail_semaphore) for job_id in items.keys()]
    )
    now = datetime.now(timezone.utc)
    results: list[dict] = []
    for detail in details:
        if not detail or detail.get("isExpired"):
            continue
        location = detail.get("location") or {}
        province = ((location.get("province") or {}).get("titleFa") or "").strip()
        city = ((location.get("city") or {}).get("titleFa") or "").strip()
        region = ((location.get("region") or {}).get("titleFa") or "").strip()
        if "البرز" not in province and not _is_alborz_location(f"{province}، {city}"):
            continue
        location_text = "، ".join([p for p in [province, city, region] if p]) or "البرز"
        company = detail.get("company") or {}
        name = company.get("name") or {}
        company_name = (name.get("titleFa") or name.get("titleEn") or "شرکت").strip()
        logo_url = company.get("logoUrl")
        has_picture = bool(company.get("hasPicture"))
        description = _clean_html(detail.get("description") or "")
        categories = [c.get("titleFa") or c.get("title") or "" for c in (detail.get("jobCategories") or [])]
        industry = (detail.get("industry") or {}).get("titleFa") or ""
        title = (detail.get("title") or "").strip()
        if not title:
            continue
        category = _classify(title, description, categories + [industry])
        requirements: list[str] = []
        for skill in detail.get("skills") or []:
            value = skill.get("titleFa") or skill.get("title")
            if value:
                requirements.append(str(value))
        for academic in detail.get("academicRequirements") or []:
            field = (academic.get("academicField") or {}).get("titleFa")
            degree = (academic.get("degreeLevel") or {}).get("titleFa")
            if field or degree:
                requirements.append(" • ".join([x for x in [degree, field] if x]))
        for software in detail.get("softwareRequirements") or []:
            value = (software.get("software") or {}).get("titleFa")
            if value:
                requirements.append(f"آشنایی با {value}")
        for language in detail.get("languageRequirements") or []:
            value = (language.get("language") or {}).get("titleFa")
            if value:
                requirements.append(f"زبان {value}")
        years = detail.get("requiredRelatedExperienceYears")
        if years:
            requirements.append(f"حداقل {years} سال سابقه مرتبط")
        work_days = detail.get("workDays")
        if work_days:
            requirements.append(f"روزهای کاری: {work_days}")
        deduped_requirements = list(dict.fromkeys([r for r in requirements if r]))
        benefits = [
            b.get("titleFa") or b.get("title") or ""
            for b in (detail.get("benefits") or [])
        ]
        company_about = ""
        for key in ("description", "shortDescription"):
            value = company.get(key)
            if isinstance(value, dict):
                company_about = (value.get("titleFa") or value.get("titleEn") or "").strip()
            elif isinstance(value, str):
                company_about = value.strip()
            if company_about:
                break
        posted = _iso((detail.get("activationTime") or {}).get("date")) or now
        expire = _iso((detail.get("expireTime") or {}).get("date"))
        if expire and expire < now:
            continue
        external_id = f"jobvision:{detail.get('id')}"
        results.append({
            "title": _trunc(title, 200),
            "company_name": _trunc(company_name, 160),
            "company_logo_url": _trunc(logo_url, 500) if has_picture else None,
            "cover_image_url": _fallback_cover(external_id),
            "category": _trunc(category, 80),
            "location": _trunc(location_text, 120),
            "employment_type": _trunc(_employment_label((detail.get("workType") or {}).get("titleFa") or ""), 60),
            "experience_level": _trunc((detail.get("seniorityLevel") or {}).get("titleFa") or "", 60),
            "salary": _trunc(_salary_label(detail.get("salary")), 80),
            "description": description,
            "company_about": _trunc(company_about, 6000),
            "responsibilities": [],
            "requirements": deduped_requirements[:20],
            "benefits": [b for b in benefits if b][:20],
            "deadline": expire,
            "remote": bool(detail.get("isRemote")),
            "source_name": SOURCE_JOBVISION,
            "source_url": _trunc(f"https://jobvision.ir/jobs/{detail.get('id')}", 1000),
            "external_id": external_id,
            "published_at": posted,
        })
    return results


def _jobinja_cards(page_html: str) -> list[dict]:
    soup = BeautifulSoup(page_html, "html.parser")
    cards: list[dict] = []
    for item in soup.select("li.c-jobListView__item"):
        link = item.select_one("a.c-jobListView__titleLink")
        if link is None:
            continue
        href = (link.get("href") or "").strip()
        title = link.get_text(" ", strip=True)
        if not href or not title:
            continue
        metas = item.select(".c-jobListView__metaItem")
        company = ""
        location = ""
        employment = ""
        if len(metas) >= 1:
            company = metas[0].get_text(" ", strip=True)
        if len(metas) >= 2:
            location = metas[1].get_text(" ", strip=True)
        if len(metas) >= 3:
            employment = metas[2].get_text(" ", strip=True)
        logo = item.select_one("img.o-listView__itemIndicatorImage")
        cards.append({
            "title": title,
            "href": href,
            "company": company.split("|")[0].strip(),
            "location": location.replace("\n", " ").strip(),
            "employment": employment.replace("\n", " ").strip(),
            "logo": (logo.get("src") if logo is not None else None),
        })
    return cards


async def _jobinja_detail(client: httpx.AsyncClient, url: str, semaphore: asyncio.Semaphore) -> dict | None:
    async with semaphore:
        try:
            response = await client.get(url)
            response.raise_for_status()
            soup = BeautifulSoup(response.text, "html.parser")
            for script in soup.find_all("script", {"type": "application/ld+json"}):
                raw = script.string or script.get_text()
                if not raw:
                    continue
                data = json.loads(raw)
                if isinstance(data, dict) and data.get("@type") == "JobPosting":
                    return data
        except Exception as exc:  # noqa: BLE001
            logger.debug("Jobinja detail failed: %s", exc)
        return None


async def _fetch_jobinja(client: httpx.AsyncClient, detail_semaphore: asyncio.Semaphore) -> list[dict]:
    cards_by_url: dict[str, dict] = {}
    for page in range(1, 3):
        try:
            response = await client.get(
                JOBINJA_LIST,
                params={"filters[locations][0]": "البرز", "page": page},
            )
            response.raise_for_status()
            for card in _jobinja_cards(response.text):
                if not _is_alborz_location(card["location"]):
                    continue
                cards_by_url.setdefault(_strip_query(card["href"]), card)
        except Exception as exc:  # noqa: BLE001
            logger.warning("Jobinja list failed (page %s): %s", page, exc)
            break
    details = await asyncio.gather(
        *[_jobinja_detail(client, url, detail_semaphore) for url in cards_by_url.keys()]
    )
    now = datetime.now(timezone.utc)
    results: list[dict] = []
    for url, (card, detail) in zip(cards_by_url.keys(), zip(cards_by_url.values(), details)):
        if not detail:
            detail = {}
        org = detail.get("hiringOrganization") or {}
        company = (org.get("name") or card["company"] or "شرکت").split("|")[0].strip()
        description = _clean_html(detail.get("description") or "")
        title = (detail.get("title") or card["title"]).strip()
        if not title:
            continue
        salary = _salary_label((detail.get("baseSalary") or {}).get("value") if isinstance(detail.get("baseSalary"), dict) else detail.get("baseSalary"))
        posted = _iso(detail.get("datePosted")) or now
        external_id = f"jobinja:{_hash(url)[:32]}"
        employment = _employment_label(card["employment"])
        results.append({
            "title": _trunc(title, 200),
            "company_name": _trunc(company, 160),
            "company_logo_url": _trunc(org.get("logo") or card["logo"], 500),
            "cover_image_url": _fallback_cover(external_id),
            "category": _trunc(_classify(title, description, [card["employment"]]), 80),
            "location": _trunc(card["location"] or "البرز", 120),
            "employment_type": _trunc(employment, 60),
            "experience_level": "",
            "salary": _trunc(salary, 80),
            "description": description,
            "company_about": _trunc(org.get("description") or "", 6000),
            "responsibilities": [],
            "requirements": [],
            "benefits": [],
            "deadline": _iso(detail.get("validThrough")),
            "remote": "دورکاری" in card["location"] or "دورکاری" in card["employment"],
            "source_name": SOURCE_JOBINJA,
            "source_url": _trunc(url, 1000),
            "external_id": external_id,
            "published_at": posted,
        })
    return results


async def refresh_jobs(db) -> dict:
    if _refresh_lock.locked():
        return {"skipped": True}
    async with _refresh_lock:
        detail_semaphore = asyncio.Semaphore(6)
        async with httpx.AsyncClient(timeout=30, follow_redirects=True, headers=_UA) as client:
            jv_jobs, ji_jobs = await asyncio.gather(
                _fetch_jobvision(client, detail_semaphore),
                _fetch_jobinja(client, detail_semaphore),
            )
            candidates = jv_jobs + ji_jobs
            logo_semaphore = asyncio.Semaphore(6)

            async def logo_for(item: dict) -> str | None:
                async with logo_semaphore:
                    return await _download_image(client, item.get("company_logo_url"), item["external_id"])

            logos = await asyncio.gather(*[logo_for(item) for item in candidates])

        inserted = 0
        updated = 0
        now = datetime.now(timezone.utc)
        existing_ids = set(
            (
                await db.execute(select(Job.external_id).where(Job.external_id.is_not(None)))
            ).scalars().all()
        )
        for item, logo in zip(candidates, logos):
            values = {
                "title": item["title"],
                "company_name": item["company_name"],
                "company_logo_url": logo,
                "cover_image_url": item["cover_image_url"],
                "category": item["category"],
                "location": item["location"],
                "employment_type": item["employment_type"],
                "experience_level": item["experience_level"],
                "salary": item["salary"],
                "description": item["description"],
                "company_about": item["company_about"],
                "responsibilities": item["responsibilities"],
                "requirements": item["requirements"],
                "benefits": item["benefits"],
                "deadline": item["deadline"],
                "remote": item["remote"],
                "source_name": item["source_name"],
                "source_url": item["source_url"],
                "external_id": item["external_id"],
                "fetched_at": now,
                "is_active": True,
                "created_at": item["published_at"],
                "updated_at": now,
            }
            if item["external_id"] in existing_ids:
                await db.execute(
                    update(Job).where(Job.external_id == item["external_id"]).values(**values)
                )
                updated += 1
            else:
                db.add(Job(**values))
                inserted += 1

        if inserted or updated:
            await db.execute(
                update(Job)
                .where(Job.source_name == "", Job.is_active.is_(True))
                .values(is_active=False)
            )
            await db.execute(
                update(Job)
                .where(
                    Job.source_name != "",
                    Job.deadline.is_not(None),
                    Job.deadline < now,
                    Job.is_active.is_(True),
                )
                .values(is_active=False)
            )
        await db.commit()
        result = {"inserted": inserted, "updated": updated, "fetched": len(candidates)}
        logger.info("job refresh complete: %s", result)
        return result


async def run() -> None:
    async with SessionLocal() as db:
        print(await refresh_jobs(db))


if __name__ == "__main__":
    asyncio.run(run())
