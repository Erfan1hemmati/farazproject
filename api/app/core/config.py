from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BASE_DIR = Path(__file__).resolve().parent.parent.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "FARAZ API"
    environment: str = "development"
    debug: bool = True
    api_prefix: str = "/api/v1"

    database_url: str = "sqlite+aiosqlite:///./hamafza.db"
    auto_create_tables: bool = True
    seed_on_startup: bool = True

    cors_origins: str = "*"

    jwt_secret: str = "change-me-in-production-hamafza-dev-secret"
    jwt_algorithm: str = "HS256"
    access_token_ttl_minutes: int = 60 * 12
    refresh_token_ttl_days: int = 30

    otp_ttl_seconds: int = 120
    otp_resend_seconds: int = 60
    otp_max_attempts: int = 5
    dev_mode: bool = True
    dev_otp_code: str = "123456"

    ai_api_key: str = ""
    ai_base_url: str = "https://api.openai.com/v1"
    ai_model: str = "gpt-4o-mini"
    ai_timeout_seconds: int = 40

    # SMS.ir (pattern/verify). Keep the API key in the environment only.
    smsir_api_key: str = ""
    smsir_template_id: int = 261257
    smsir_base_url: str = "https://api.sms.ir/v1"
    smsir_code_parameter: str = "CODE"
    sms_timeout_seconds: int = 20

    upload_dir: str = str(BASE_DIR / "app" / "static" / "uploads")
    static_dir: str = str(BASE_DIR / "app" / "static")
    max_upload_mb: int = 5

    sample_city: str = "تهران"
    sample_lat: float = 35.7000
    sample_lng: float = 51.4000

    redis_url: str = ""
    realtime_url: str = "http://localhost:8080"
    realtime_internal_key: str = "hamafza-internal-dev-key"

    # Panel password logins (change these in production)
    admin_panel_password: str = "faraz-admin"
    municipal_panel_password: str = "faraz-municipal"

    # Live bus tracking (can be tuned per deployment)
    driver_location_interval_seconds: int = 5
    driver_location_distance_filter_meters: int = 10
    bus_live_window_seconds: int = 900
    driver_route_tolerance_meters: float = 500.0
    demo_bus_simulation: bool = True
    demo_bus_simulation_interval_seconds: int = 3
    demo_bus_speed_kmh: float = 18.0

    # Payments (Zarinpal)
    zarinpal_merchant_id: str = "dc6cdc8f-928e-4a26-a274-d0c2e44e940d"
    zarinpal_base_url: str = "https://payment.zarinpal.com"
    zarinpal_callback_url: str = ""
    public_base_url: str = "http://localhost:8001"

    @property
    def cors_origin_list(self) -> list[str]:
        values = [o.strip() for o in self.cors_origins.split(",") if o.strip()]
        return values or ["*"]

    @property
    def is_dev(self) -> bool:
        # OTP dev-code fallback is controlled explicitly. Never infer it from
        # ENVIRONMENT, otherwise a production-like deployment with
        # ENVIRONMENT=development would silently accept the fixed dev code.
        return bool(self.dev_mode)


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
