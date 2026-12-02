"""
Django settings for Industrial Projects & Maintenance Management System.
Configured for 100% free self-hosted Windows Server deployment (Waitress + NSSM)
with local LAN and Tailscale Funnel HTTPS reverse-proxy support.
"""
import mimetypes
import os
import sys
from datetime import timedelta
from pathlib import Path

# Ensure Windows static/media serving uses proper ES module, WASM & SVG MIME types
mimetypes.add_type("text/javascript", ".js", True)
mimetypes.add_type("text/javascript", ".mjs", True)
mimetypes.add_type("application/wasm", ".wasm", True)
mimetypes.add_type("image/svg+xml", ".svg", True)

import dj_database_url
from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent

_OPENSW_DIR = str(BASE_DIR / "third_party" / "opensw")
if _OPENSW_DIR not in sys.path:
    sys.path.insert(0, _OPENSW_DIR)

# Load environment variables from backend/.env if present
load_dotenv(BASE_DIR / ".env")


def _env_bool(name: str, default: bool = False) -> bool:
    val = os.getenv(name)
    if val is None:
        return default
    return val.strip().lower() in {"1", "true", "yes", "on"}


def _env_list(name: str, default: str = "") -> list[str]:
    raw = os.getenv(name, default)
    return [item.strip() for item in raw.split(",") if item.strip()]


SECRET_KEY = os.getenv(
    "SECRET_KEY",
    "django-insecure-dev-only-change-in-production-9f8a7b6c5d4e3f2a1b0c",
)

DEBUG = _env_bool("DEBUG", default=True)
APP_VERSION = "1.0.0"
FACTORY_NAME = os.getenv("FACTORY_NAME", "Industrial Projects & Maintenance")

# Reverse proxy & Tailscale Funnel HTTPS readiness
SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
USE_X_FORWARDED_HOST = True

# Dynamic hosts for LAN IPs + Tailscale Funnel (.ts.net)
ALLOWED_HOSTS = _env_list(
    "ALLOWED_HOSTS",
    "localhost,127.0.0.1,.ts.net,testserver",
)
if DEBUG and "*" not in ALLOWED_HOSTS:
    ALLOWED_HOSTS.append("*")

CORS_ALLOWED_ORIGINS = _env_list(
    "CORS_ALLOWED_ORIGINS",
    "http://localhost:8000,http://127.0.0.1:8000",
)

CSRF_TRUSTED_ORIGINS = _env_list(
    "CSRF_TRUSTED_ORIGINS",
    "http://localhost:8000,http://127.0.0.1:8000,https://*.ts.net",
)

if _env_bool("ALLOW_LAN_AND_TAILSCALE_CORS", default=True):
    CORS_ALLOWED_ORIGIN_REGEXES = [
        r"^http://(localhost|127\.0\.0\.1)(:\d+)?$",
        r"^http://10\.\d{1,3}\.\d{1,3}\.\d{1,3}(:\d+)?$",
        r"^http://172\.(1[6-9]|2\d|3[0-1])\.\d{1,3}\.\d{1,3}(:\d+)?$",
        r"^http://192\.168\.\d{1,3}\.\d{1,3}(:\d+)?$",
        r"^https://.*\.ts\.net$",
    ]

CORS_ALLOW_CREDENTIALS = True

# Application definition
INSTALLED_APPS = [
    # Modern Clean Admin UI (must precede django.contrib.admin)
    "unfold",
    "unfold.contrib.filters",
    "unfold.contrib.forms",
    # Django Core
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    # Third-Party
    "corsheaders",
    "rest_framework",
    "rest_framework_simplejwt",
    "django_filters",
    "drf_spectacular",
    # Local Domain Apps
    "apps.accounts",
    "apps.projects",
    "apps.attendance",
    "apps.notifications",
    "apps.chat",
    "apps.reports",
    "apps.documents",
    "apps.webapp",
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "whitenoise.middleware.WhiteNoiseMiddleware",
    "corsheaders.middleware.CorsMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "apps.notifications.middleware.CurrentActorMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "config.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [BASE_DIR / "templates"],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.debug",
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
                "apps.webapp.context_processors.webapp_context",
            ],
        },
    },
]

WSGI_APPLICATION = "config.wsgi.application"
ASGI_APPLICATION = "config.asgi.application"

# Database: PostgreSQL via DATABASE_URL with automatic fallback to SQLite
_database_url = os.getenv("DATABASE_URL", "").strip()
if _database_url:
    DATABASES = {
        "default": dj_database_url.parse(
            _database_url,
            conn_max_age=600,
            conn_health_checks=True,
        )
    }
else:
    DATABASES = {
        "default": {
            "ENGINE": "django.db.backends.sqlite3",
            "NAME": BASE_DIR / "db.sqlite3",
        }
    }

# Custom User Model
AUTH_USER_MODEL = "accounts.User"

AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator"},
    {"NAME": "django.contrib.auth.password_validation.MinimumLengthValidator"},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
    {"NAME": "django.contrib.auth.password_validation.NumericPasswordValidator"},
]

# Internationalization
LANGUAGE_CODE = "en-us"
TIME_ZONE = os.getenv("TIME_ZONE", "Africa/Cairo")
USE_I18N = True
USE_TZ = True

# Static & Media Files
STATIC_URL = "/static/"
STATIC_ROOT = BASE_DIR / "staticfiles"
STATICFILES_DIRS = [BASE_DIR / "static"]

# Web Session Auth Redirects
LOGIN_URL = "/login/"
LOGIN_REDIRECT_URL = "/dashboard/"
LOGOUT_REDIRECT_URL = "/login/"
STORAGES = {
    "default": {
        "BACKEND": "django.core.files.storage.FileSystemStorage",
    },
    "staticfiles": {
        "BACKEND": "whitenoise.storage.CompressedStaticFilesStorage",
    },
}

MEDIA_URL = "/media/"
MEDIA_ROOT = BASE_DIR / "media"
SERVE_MEDIA = _env_bool("SERVE_MEDIA", default=True)

# Allow uploading multiple high-resolution field photos in a single update request
DATA_UPLOAD_MAX_MEMORY_SIZE = 100 * 1024 * 1024  # 100 MB
FILE_UPLOAD_MAX_MEMORY_SIZE = 25 * 1024 * 1024   # 25 MB
DATA_UPLOAD_MAX_NUMBER_FILES = 50

DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

# Django REST Framework
REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": (
        "rest_framework_simplejwt.authentication.JWTAuthentication",
    ),
    "DEFAULT_PERMISSION_CLASSES": (
        "rest_framework.permissions.IsAuthenticated",
    ),
    "DEFAULT_FILTER_BACKENDS": (
        "django_filters.rest_framework.DjangoFilterBackend",
        "rest_framework.filters.SearchFilter",
        "rest_framework.filters.OrderingFilter",
    ),
    "DEFAULT_PAGINATION_CLASS": "config.pagination.StandardResultsSetPagination",
    "PAGE_SIZE": 50,
    "DEFAULT_SCHEMA_CLASS": "drf_spectacular.openapi.AutoSchema",
}

# SimpleJWT Configuration (field-friendly lifetimes for offline resilience)
SIMPLE_JWT = {
    "ACCESS_TOKEN_LIFETIME": timedelta(hours=12),
    "REFRESH_TOKEN_LIFETIME": timedelta(days=30),
    "ROTATE_REFRESH_TOKENS": True,
    "BLACKLIST_AFTER_ROTATION": False,
    "UPDATE_LAST_LOGIN": True,
    "AUTH_HEADER_TYPES": ("Bearer",),
}

# OpenAPI / Swagger UI
SPECTACULAR_SETTINGS = {
    "TITLE": "Industrial Projects & Maintenance API",
    "DESCRIPTION": (
        "Offline-first industrial Projects & Maintenance Management System API "
        "with Smart Dual-URL (LAN / Tailscale Funnel) support, idempotent sync, "
        "daily roster tracking, Telegram alerts, and RTL PDF reports."
    ),
    "VERSION": APP_VERSION,
    "SERVE_INCLUDE_SCHEMA": False,
    "COMPONENT_SPLIT_REQUEST": True,
}

# Smart Dual-URL Onboarding & Telegram Settings
LAN_SERVER_URL = os.getenv("LAN_SERVER_URL", "http://192.168.1.50:8000").rstrip("/")
REMOTE_SERVER_URL = os.getenv("REMOTE_SERVER_URL", "").rstrip("/")
for _origin in (LAN_SERVER_URL, REMOTE_SERVER_URL):
    if _origin and _origin.startswith(("http://", "https://")) and _origin not in CSRF_TRUSTED_ORIGINS:
        CSRF_TRUSTED_ORIGINS.append(_origin)
TELEGRAM_BOT_TOKEN = os.getenv("TELEGRAM_BOT_TOKEN", "").strip()
TELEGRAM_GROUP_CHAT_ID = os.getenv("TELEGRAM_GROUP_CHAT_ID", "").strip()

# Fonts directory for ReportLab RTL Arabic PDF generation
FONTS_DIR = BASE_DIR / "assets" / "fonts"

# CAD Auto-Conversion & Design Documents
CAD_CONVERTER_ENABLED = _env_bool("CAD_CONVERTER_ENABLED", default=True)
CAD_CONVERTER_INPROCESS = _env_bool("CAD_CONVERTER_INPROCESS", default=True)
SOLIDWORKS_ENABLED = _env_bool("SOLIDWORKS_ENABLED", default=True)
ACCORECONSOLE_PATH = os.getenv(
    "ACCORECONSOLE_PATH",
    r"C:\Program Files\Autodesk\AutoCAD 2027\accoreconsole.exe",
)
ODA_CONVERTER_PATH = os.getenv(
    "ODA_CONVERTER_PATH",
    r"C:\Program Files\ODA\ODAFileConverter\ODAFileConverter.exe",
)
CAD_CONVERSION_TIMEOUT_SEC = int(os.getenv("CAD_CONVERSION_TIMEOUT_SEC", "600"))
DOCUMENT_MAX_UPLOAD_MB = int(os.getenv("DOCUMENT_MAX_UPLOAD_MB", "1024"))

# Django Unfold — Modern Clean Blue Industrial Theme
UNFOLD = {
    "SITE_TITLE": f"{FACTORY_NAME} — Admin",
    "SITE_HEADER": FACTORY_NAME,
    "SITE_SUBHEADER": "Projects & Maintenance Control Center",
    "SHOW_HISTORY": True,
    "SHOW_VIEW_ON_SITE": False,
    "COLORS": {
        "primary": {
            "50": "oklch(97% .014 254.604)",
            "100": "oklch(93.2% .032 255.585)",
            "200": "oklch(88.2% .059 254.128)",
            "300": "oklch(80.9% .105 251.813)",
            "400": "oklch(70.7% .165 254.624)",
            "500": "oklch(62.3% .214 259.815)",
            "600": "oklch(54.6% .245 262.881)",
            "700": "oklch(48.8% .243 264.376)",
            "800": "oklch(42.4% .199 265.638)",
            "900": "oklch(37.9% .146 265.522)",
            "950": "oklch(28.2% .091 267.935)",
        },
    },
    "SIDEBAR": {
        "show_search": True,
        "show_all_applications": True,
    },
}

LOGGING = {
    "version": 1,
    "disable_existing_loggers": False,
    "formatters": {
        "standard": {
            "format": "[%(asctime)s] %(levelname)s %(name)s: %(message)s",
        },
    },
    "handlers": {
        "console": {
            "class": "logging.StreamHandler",
            "formatter": "standard",
        },
    },
    "root": {
        "handlers": ["console"],
        "level": "INFO",
    },
}
