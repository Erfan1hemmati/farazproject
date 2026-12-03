"""Provider-independent AI abstraction.

If `AI_API_KEY` is configured the assistant talks to an OpenAI-compatible
chat-completions endpoint. Otherwise (or on provider failure) a clearly labelled
deterministic demo engine answers so the product remains usable without secrets.
"""

from __future__ import annotations

import logging

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)

SYSTEM_PROMPT = (
    "تو «دستیار هوشمند فراز» هستی؛ یک دستیار فارسی‌زبان برای پلتفرم شهر هوشمند و توانمندسازی جوانان. "
    "پاسخ‌ها را کوتاه، دقیق، عملی و با لحن صمیمی اما حرفه‌ای بنویس. "
    "می‌توانی درباره فرصت‌های شغلی، یادگیری، ایده‌پردازی، مسابقات، خدمات شهری و ثبت گزارش شهری راهنمایی کنی. "
    "اطلاعات نادرست نساز و اگر به داده رسمی نیاز بود، کاربر را به بخش مربوطه در فراز ارجاع بده."
)

DEMO_NOTE = "\n\n(این پاسخ در حالت نمایشی و بدون اتصال به مدل زنده تولید شده است.)"


def _demo_reply(message: str) -> str:
    text = message.strip()
    lower = text

    if any(k in lower for k in ("شغل", "کار", "رزومه", "استخدام", "مسیر حرفه")):
        return (
            "برای مسیر شغلی، پیشنهاد می‌کنم سه قدم را همین امروز شروع کنی:\n\n"
            "۱. هدف شغلی‌ات را روشن کن: دو نقش نزدیک به مهارت‌های فعلی و دو نقش آرمانی را بنویس.\n"
            "۲. شکاف مهارتی را مشخص کن: برای هر نقش، سه مهارت کلیدی را فهرست کن و مشخص کن کدام‌ها را نداری.\n"
            "۳. یک اقدام کوچک انجام بده: رزومه یک‌صفحه‌ای بساز، یکی از دوره‌های بخش «آموزش» را شروع کن و در بخش «اشتغال» برای دو فرصت مناسب درخواست بفرست.\n\n"
            "اگر بخواهی، می‌توانم برای نوشتن خلاصه حرفه‌ای رزومه هم کمک کنم؛ فقط رشته، سطح تجربه و مهارت‌های اصلی‌ات را بگو."
        )
    if any(k in lower for k in ("ایده", "نوآوری", "استارتاپ", "کسب‌وکار")):
        return (
            "برای ارزیابی ایده، چهار پرسش را بررسی کن:\n\n"
            "۱. مسئله واقعی چیست و چه کسی از آن رنج می‌برد؟\n"
            "۲. راهکار تو چه تفاوتی با گزینه‌های موجود دارد؟\n"
            "۳. کوچک‌ترین نسخه قابل آزمایش چیست و با چه منابعی در دو هفته قابل ساخت است؟\n"
            "۴. شاخص موفقیت را چطور اندازه می‌گیری؟\n\n"
            "ایده‌ات را در بخش «ایده‌پردازی» ثبت کن؛ با این کار بازخورد می‌گیری و می‌توانی هم‌تیمی و درخواست همکاری پیدا کنی."
        )
    if any(k in lower for k in ("آموزش", "مهارت", "یادگیری", "دوره", "برنامه‌نویس")):
        return (
            "انتخاب مسیر یادگیری را بر اساس هدف شغلی انجام بده، نه فقط علاقه عمومی. پیشنهاد عملی:\n\n"
            "• اگر به فناوری علاقه داری: از یک دوره پروژه‌محور برنامه‌نویسی شروع کن و هفته‌ای ۶ تا ۸ ساعت تمرین کن.\n"
            "• اگر به مهارت‌های نرم نیاز داری: ارتباط مؤثر، مدیریت زمان و کار تیمی را در اولویت بگذار.\n"
            "• اگر به دنبال هوش مصنوعی هستی: ابتدا مبانی داده و پایتون، سپس دوره مبانی هوش مصنوعی.\n\n"
            "در بخش «آموزش» می‌توانی دوره‌ها را بر اساس دسته‌بندی فیلتر کنی و پیشرفتت را دنبال کنی."
        )
    if any(k in lower for k in ("شهر", "گزارش", "خدمات", "شهرداری", "آسفالت", "زباله")):
        return (
            "برای مسائل شهری، مسیر پیشنهادی این است:\n\n"
            "۱. اگر مشکل مشخصی می‌بینی، از بخش «شهر من» و گزینه «ثبت گزارش شهری» استفاده کن؛ موقعیت را روی نقشه انتخاب کن و در صورت امکان تصویر اضافه کن.\n"
            "۲. کد پیگیری را نگه دار؛ وضعیت از «ثبت‌شده» تا «حل‌شده» در بخش گزارش‌های من قابل مشاهده است.\n"
            "۳. برای درخواست خدمات، بخش «خدمات» را ببین. در نسخه MVP درخواست داخل فراز ثبت می‌شود و کد پیگیری می‌گیری.\n\n"
            "اگر مشکل اورژانسی و امنیتی است، حتماً با مراجع مربوطه تماس بگیر."
        )
    if any(k in lower for k in ("فرصت", "مسابقه", "رویداد", "جوان")):
        return (
            "فرصت‌های مناسب را بر اساس سه فیلتر انتخاب کن: مهارت، زمان در دسترس و هدف رشد.\n\n"
            "• فرصت‌های شغلی ویژه را در «اشتغال» ببین و موارد مورد علاقه را ذخیره کن.\n"
            "• برای تجربه‌سازی، مسابقات و رویدادهای بخش «مسابقات» را بررسی کن.\n"
            "• اگر ایده داری، پیش از فرصت‌های بزرگ، یک نمونه اولیه کوچک بساز.\n\n"
            "می‌توانی علاقه‌مندی‌هایت را در پروفایل به‌روز کنی تا پیشنهادهای مرتبط‌تری دریافت کنی."
        )
    return (
        "سلام! من دستیار فراز هستم. می‌توانم در این موارد کمکت کنم:\n\n"
        "• انتخاب مسیر شغلی و آماده‌سازی رزومه\n"
        "• پیشنهاد مسیر یادگیری و مهارت\n"
        "• بررسی و بهبود ایده\n"
        "• راهنمایی برای خدمات و گزارش‌های شهری\n\n"
        "کافی است کمی بیشتر بگویی چه هدفی داری تا پیشنهاد دقیق‌تری بدهم."
    )


async def _live_reply(messages: list[dict]) -> str:
    base = settings.ai_base_url.rstrip("/")
    headers = {"Authorization": f"Bearer {settings.ai_api_key}"}
    payload = {
        "model": settings.ai_model,
        "messages": [{"role": "system", "content": SYSTEM_PROMPT}, *messages],
        "temperature": 0.6,
        "max_tokens": 700,
    }
    async with httpx.AsyncClient(timeout=settings.ai_timeout_seconds) as client:
        response = await client.post(f"{base}/chat/completions", headers=headers, json=payload)
        response.raise_for_status()
        data = response.json()
        content = data["choices"][0]["message"]["content"]
        if not isinstance(content, str) or not content.strip():
            raise ValueError("empty completion")
        return content.strip()


async def generate_reply(messages: list[dict], last_user_message: str) -> tuple[str, str]:
    """Returns (text, mode) where mode is 'live' or 'demo'."""
    if settings.ai_api_key:
        try:
            return await _live_reply(messages), "live"
        except Exception as exc:  # noqa: BLE001 - graceful degradation is intentional
            logger.warning("AI provider failed, falling back to demo mode: %s", exc)
            return _demo_reply(last_user_message) + "\n\n(سرویس هوش مصنوعی در دسترس نبود؛ این پاسخ نمایشی است.)", "demo"
    return _demo_reply(last_user_message) + DEMO_NOTE, "demo"
