"""Alborz news aggregation.

The MVP uses Bing News' public RSS results to discover Alborz/Karaj stories, keeps
only credible Iranian news domains, stores a short summary + image, and always
links back to the original publisher. Images are mirrored locally so the app has
stable media URLs. Production should use publisher-approved feeds/APIs.
"""

from __future__ import annotations

import asyncio
import hashlib
import html
import logging
import re
from datetime import datetime, timedelta, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

import httpx
from sqlalchemy import select, update

from app.core.config import settings
from app.core.database import SessionLocal
from app.models import News, NewsSource

logger = logging.getLogger(__name__)

BING_URL = "https://www.bing.com/news/search"
QUERIES = [
    "البرز",
    "کرج",
    "فردیس",
    "هشتگرد",
    "نظرآباد",
    "طالقان",
    "اشتهارد",
    "ساوجبلاغ",
    "چهارباغ",
    "کمالشهر",
    "محمدشهر",
    "ماهدشت",
    "گرمدره",
    "آسارا",
    "تنکمان",
    "کوهسار",
    "گلسار",
    "site:farsnews.ir البرز",
    "site:khabaronline.ir البرز",
    "site:tasnimnews.ir البرز",
    "site:tasnimnews.com البرز",
    "site:irna.ir البرز",
    "site:isna.ir البرز",
    "site:mehrnews.com البرز",
]

SOURCE_NAMES = {
    "khabaronline.ir": "خبر آنلاین",
    "farsnews.ir": "خبرگزاری فارس",
    "farsnews.com": "خبرگزاری فارس",
    "tasnimnews.com": "خبرگزاری تسنیم",
    "tasnimnews.ir": "خبرگزاری تسنیم",
    "irna.ir": "خبرگزاری ایرنا",
    "isna.ir": "خبرگزاری ایسنا",
    "mehrnews.com": "خبرگزاری مهر",
    "yjc.ir": "باشگاه خبرنگاران جوان",
    "iribnews.ir": "خبرگزاری صداوسیما",
    "ilna.ir": "خبرگزاری ایلنا",
    "imna.ir": "خبرگزاری ایمنا",
    "hamshahrionline.ir": "همشهری آنلاین",
    "donya-e-eqtesad.com": "دنیای اقتصاد",
}

ALBORZ_KEYWORDS = [
    "البرز", "کرج", "فردیس", "هشتگرد", "نظرآباد", "طالقان", "اشتهارد",
    "ساوجبلاغ", "چهارباغ", "کمالشهر", "محمدشهر", "ماهدشت", "گرمدره",
    "آسارا", "تنکمان", "کوهسار", "گلسار",
]

CATEGORY_RULES: list[tuple[str, list[str]]] = [
    ("شهر و عمران", [
        "شهردار", "شهرداری", "عمران", "مترو", "اتوبوس", "خیابان", "پل", "جاده",
        "محور", "تردد", "راهدار", "پروژه", "فضای سبز", "آسفالت", "ساختمان", "مسکن",
        "آب", "سد", "فاضلاب", "پسماند", "حمل‌ونقل", "پارک",
    ]),
    ("اقتصاد", [
        "اقتصاد", "بازار", "قیمت", "سرمایه", "تولید", "بیمه", "اشتغال", "صنعت",
        "تجارت", "گاز", "برق", "بانک", "مالیات", "کشاورزی", "گردشگری", "سرمایه‌گذاری",
    ]),
    ("ورزش", [
        "ورزش", "فوتبال", "لیگ", "تیم", "شمشیربازی", "کشتی", "والیبال", "فوتسال",
        "ورزشگاه", "قهرمانی", "بازی", "المپیک",
    ]),
    ("فرهنگ و هنر", [
        "فرهنگ", "هنر", "سینما", "تئاتر", "کتاب", "موسیقی", "جشنواره",
        "نمایشگاه", "شعر", "ادبیات", "میراث", "گردشگری",
    ]),
    ("سلامت", [
        "سلامت", "بیمارستان", "پزشک", "دارو", "آلودگی", "کرونا", "درمان",
        "اورژانس", "بهداشت", "هوای", "غبار", "سوختگی",
    ]),
    ("آموزش", [
        "آموزش", "دانشگاه", "مدرسه", "دانش‌آموز", "دانشجو", "کنکور", "علمی",
        "پژوهش", "کلاس درس", "معلم",
    ]),
    ("حوادث", [
        "حادثه", "تصادف", "آتش", "سیل", "بهمن", "واژگونی", "غرق", "انفجار",
        "نزاع", "سرقت", "پلیس", "امداد", "نجات",
    ]),
    ("سیاسی و اجتماعی", [
        "استاندار", "فرماندار", "نماینده", "شورا", "اجتماعی", "انتخابات",
        "بخشدار", "مدیرکل", "دولت", "مجلس", "سازمان",
    ]),
]

_IMAGE_DIR = Path(settings.static_dir) / "news"
_UA = {"User-Agent": "Mozilla/5.0 (compatible; FarazNews/1.0)"}
_refresh_lock = asyncio.Lock()


def _local(tag: str) -> str:
    return tag.split("}")[-1]


def _child(item, name: str) -> str:
    for child in list(item):
        if _local(child.tag) == name:
            return (child.text or "").strip()
    return ""


def _clean_html(value: str) -> str:
    value = html.unescape(value or "")
    value = re.sub(r"<script.*?</script>", " ", value, flags=re.I | re.S)
    value = re.sub(r"<style.*?</style>", " ", value, flags=re.I | re.S)
    value = re.sub(r"<[^>]+>", " ", value)
    value = re.sub(r"\s+", " ", value)
    return value.strip()


def _parse_date(value: str) -> datetime | None:
    try:
        dt = parsedate_to_datetime(value)
    except (TypeError, ValueError, OverflowError):
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _original_url(link: str) -> str:
    try:
        query = parse_qs(urlparse(link).query)
    except ValueError:
        return link
    original = unquote(query.get("url", [""])[0])
    if original:
        return original
    return link


def _domain(url: str) -> str:
    host = urlparse(url).netloc.lower()
    if host.startswith("www."):
        host = host[4:]
    return host


def _classify(title: str, summary: str) -> str:
    # Prefer title matches so a bus story with an air-quality sentence in the
    # description is not filed under health.
    for category, keywords in CATEGORY_RULES:
        if any(k in title for k in keywords):
            return category
    for category, keywords in CATEGORY_RULES:
        if any(k in summary for k in keywords):
            return category
    return "البرز"


def _is_relevant(title: str, summary: str) -> bool:
    text = f"{title} {summary}"
    return any(k in text for k in ALBORZ_KEYWORDS)


async def _fetch_query(
    client: httpx.AsyncClient,
    query: str,
    semaphore: asyncio.Semaphore,
    source_names: dict[str, str],
) -> list[dict]:
    async with semaphore:
        try:
            response = await client.get(
                BING_URL,
                params={"q": query, "format": "rss", "mkt": "fa-IR", "setlang": "fa"},
            )
            response.raise_for_status()
            import xml.etree.ElementTree as ET

            root = ET.fromstring(response.content)
        except Exception as exc:  # noqa: BLE001
            logger.warning("news feed query failed (%s): %s", query, exc)
            return []

    now = datetime.now(timezone.utc)
    cutoff = now - timedelta(days=90)
    results: list[dict] = []
    for item in root.findall(".//item"):
        title = _child(item, "title")
        summary = _clean_html(_child(item, "description"))
        link = _original_url(_child(item, "link"))
        published = _parse_date(_child(item, "pubDate"))
        if not title or not link or published is None:
            continue
        if published < cutoff:
            continue
        source_domain = _domain(link)
        source_name = source_names.get(source_domain)
        if source_name is None:
            continue
        if not _is_relevant(title, summary):
            continue
        image_url = _child(item, "Image")
        if image_url.startswith("http://"):
            image_url = "https://" + image_url[7:]
        results.append({
            "title": title,
            "summary": summary,
            "source_name": source_name,
            "source_url": link,
            "source_domain": source_domain,
            "published_at": published,
            "category": _classify(title, summary),
            "image_url": image_url,
            "external_id": hashlib.sha256(link.encode("utf-8")).hexdigest(),
        })
    return results


async def _download_image(client: httpx.AsyncClient, item: dict, semaphore: asyncio.Semaphore) -> str:
    _IMAGE_DIR.mkdir(parents=True, exist_ok=True)
    external = item["external_id"]
    existing = list(_IMAGE_DIR.glob(f"{external[:24]}.*"))
    if existing:
        return f"/static/news/{existing[0].name}"

    async with semaphore:
        url = item.get("image_url") or ""
        if url:
            try:
                response = await client.get(url, timeout=20)
                if response.status_code == 200 and len(response.content) <= 4 * 1024 * 1024:
                    content_type = response.headers.get("content-type", "").split(";")[0]
                    suffix = {
                        "image/jpeg": ".jpg",
                        "image/png": ".png",
                        "image/webp": ".webp",
                    }.get(content_type, ".jpg")
                    if content_type.startswith("image/"):
                        path = _IMAGE_DIR / f"{external[:24]}{suffix}"
                        path.write_bytes(response.content)
                        return f"/static/news/{path.name}"
            except Exception as exc:  # noqa: BLE001
                logger.debug("news image download failed: %s", exc)

    fallback = 1 + (int(external[:4], 16) % 6)
    return f"/static/covers/news-{fallback}.jpg"


async def refresh_news(db, *, max_age_days: int = 90) -> dict:
    """Fetch, filter and upsert Alborz news. Safe to run periodically."""
    if _refresh_lock.locked():
        return {"skipped": True}
    async with _refresh_lock:
        semaphore = asyncio.Semaphore(4)
        image_semaphore = asyncio.Semaphore(6)
        source_rows = (
            await db.execute(select(NewsSource).where(NewsSource.is_active.is_(True)))
        ).scalars().all()
        source_names = {row.domain: row.name for row in source_rows} or dict(SOURCE_NAMES)
        async with httpx.AsyncClient(
            timeout=20,
            follow_redirects=True,
            headers=_UA,
        ) as client:
            batches = await asyncio.gather(
                *[_fetch_query(client, query, semaphore, source_names) for query in QUERIES]
            )
            collected: dict[str, dict] = {}
            for batch in batches:
                for item in batch:
                    collected.setdefault(item["external_id"], item)

            existing_ids = set(
                (
                    await db.execute(
                        select(News.external_id).where(News.external_id.is_not(None))
                    )
                ).scalars().all()
            )
            candidates = list(collected.values())
            image_urls = await asyncio.gather(
                *[_download_image(client, item, image_semaphore) for item in candidates]
            )

        inserted = 0
        updated = 0
        now = datetime.now(timezone.utc)
        cutoff = now - timedelta(days=max_age_days)
        for item, cover_url in zip(candidates, image_urls):
            if item["published_at"] < cutoff:
                continue
            summary = item["summary"] or item["title"]
            if len(summary) > 700:
                summary = summary[:697].rstrip() + "..."
            values = {
                "title": item["title"],
                "summary": summary,
                "content": summary,
                "category": item["category"],
                "cover_image_url": cover_url,
                "author": item["source_name"],
                "published_at": item["published_at"],
                "reading_minutes": max(1, len(summary) // 180),
                "featured": False,
                "source_name": item["source_name"],
                "source_url": item["source_url"],
                "external_id": item["external_id"],
                "fetched_at": now,
                "is_active": True,
            }
            if item["external_id"] in existing_ids:
                await db.execute(
                    update(News).where(News.external_id == item["external_id"]).values(**values)
                )
                updated += 1
            else:
                db.add(News(**values))
                inserted += 1

        if inserted or updated:
            # The shipped seed content is demo material; once real articles exist,
            # remove it from public lists.
            await db.execute(
                update(News)
                .where(News.source_name == "", News.is_active.is_(True))
                .values(is_active=False)
            )
        await db.commit()
        result = {
            "inserted": inserted,
            "updated": updated,
            "fetched": len(candidates),
        }
        logger.info("news refresh complete: %s", result)
        return result


async def run() -> None:
    async with SessionLocal() as db:
        result = await refresh_news(db)
        print(result)


if __name__ == "__main__":
    asyncio.run(run())
