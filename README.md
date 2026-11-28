# Industrial Projects & Maintenance Management System

A complete, production-ready, **100% free self-hosted** monorepo engineered for factory Projects & Maintenance teams (Lead Engineer, 4+ Mechanical Technicians, and Department Manager).

- **Zero Paid Cloud Dependencies:** Local Windows Server disk media storage (with Pillow thumbnails), free **Telegram Bot** real-time notifications, and free permanent external HTTPS via **Tailscale Funnel** (`https://<hostname>.<tailnet>.ts.net`).
- **Offline-First Shop-Floor Resilience:** Drift SQLite read cache + ordered `SyncQueue` outbox with client-generated `UUIDv4` (`client_uuid`) idempotency so duplicate records are impossible even on intermittent factory Wi-Fi.
- **Smart Dual-URL Auto-Switching:** Probes factory **LAN HTTP** (strict `1000ms` timeout, zero external bandwidth) before failing over transparently to **Tailscale Funnel HTTPS** (`3500ms` timeout) and finally **Offline Mode**.
- **Modern Clean Blue Bilingual UI:** High-contrast industrial design in a crisp cobalt/sky-blue Light & Dark palette with instant **Arabic RTL (`Cairo`) / English LTR (`Inter`)** switching.

---

## Monorepo Structure

```text
.
├── backend/                        # Django 5 + DRF + Unfold Admin + Waitress
│   ├── config/                     # settings.py, urls.py, wsgi.py, asgi.py, pagination.py
│   ├── apps/
│   │   ├── accounts/               # Custom User, 4-Role RBAC, JWT Auth, QR Setup payload
│   │   ├── projects/               # Projects, weighted Tasks, Updates, Photos, Comments, Dashboard
│   │   ├── attendance/             # Daily Roster, Atomic Bulk-Upsert, Monthly Workload Reports
│   │   ├── notifications/          # Non-blocking Async Telegram Bot Dispatcher
│   │   └── reports/                # Bilingual WhatsApp/Telegram Formatter + Pure-Python RTL PDF
│   ├── assets/fonts/               # Bundled Cairo TTF fonts (full Arabic + Latin glyphs)
│   ├── deploy/                     # start_server.bat, nssm_service_guide.md, setup_tailscale_funnel.md
│   ├── requirements.txt
│   └── .env.example
├── mobile/                         # Flutter 3 (Android-first, cross-platform ready)
│   ├── android/app/src/main/res/xml/network_security_config.xml
│   ├── assets/fonts/               # Bundled offline Cairo & Inter TTF fonts
│   ├── lib/
│   │   ├── core/
│   │   │   ├── config/             # Dual-URL ConnectionManager, GoRouter, AppPreferences
│   │   │   ├── network/            # Dio Client, JWT Auto-Refresh, LAN->Remote Auto-Failover
│   │   │   ├── database/           # Drift SQLite Local Cache + Ordered SyncQueue Outbox
│   │   │   ├── sync/               # Offline Sync Engine + On-Device WebP Photo Compressor
│   │   │   ├── l10n/               # app_en.arb & app_ar.arb (zero hardcoded strings)
│   │   │   ├── models/             # Immutable Domain Models
│   │   │   ├── theme/              # Modern Clean Blue Light/Dark Theme (Cairo / Inter)
│   │   │   └── widgets/            # Persistent AppBar Connection Pill & Sync Badges
│   │   └── features/
│   │       ├── auth/               # Login, Dual-URL Ping Setup & QR Scanner
│   │       ├── dashboard/          # KPI Summary Cards, Quick Actions, Activity Feed
│   │       ├── projects/           # Filterable Projects List, 3-Tab Detail, Zoomable Gallery
│   │       ├── updates/            # Fast Field Update Composer + Multi-Photo WebP Capture
│   │       ├── attendance/         # 30-Second Daily Roster + Monthly Technician Report
│   │       ├── reports/            # Daily Summary Preview, Copy, Share, RTL PDF, Telegram Push
│   │       └── settings/           # Language/Theme Toggle, Dual-URL Diagnostics, Sync Queue Inspector
│   └── pubspec.yaml
└── README.md
```

---

## 1. Backend Quick Start (`/backend`)

### Local Development Setup
```powershell
cd backend
python -m venv venv
.\venv\Scripts\pip.exe install -r requirements.txt
copy .env.example .env
.\venv\Scripts\python.exe manage.py migrate
.\venv\Scripts\python.exe manage.py seed_demo_data
.\venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000
```

### Seeded Demo Accounts (`seed_demo_data`)
| Role | Username | Password | Permissions |
| :--- | :--- | :--- | :--- |
| **ADMIN** | `admin` | `Admin123!` | Full access, Django Unfold Admin, user management, project deletion |
| **ENGINEER** | `eng_karim` | `User1234!` | Manage projects/tasks, log updates, edit daily roster, generate/send reports, show team QR |
| **MANAGER** | `mgr_tarek` | `User1234!` | Read-only projects/attendance/reports, post comments/@mentions, generate/send daily summaries |
| **TECHNICIAN** | `tech_ahmed`, `tech_mahmoud`, `tech_youssef`, `tech_mostafa` | `User1234!` | View assigned/open projects, toggle assigned task status, log updates/photos/comments, view own attendance |

### Key Backend Endpoints (`/api/v1/`)
- **Health & Setup:** `GET /health/`, `GET /setup/qr-payload/`
- **Docs & Admin:** Swagger UI `/api/docs/`, OpenAPI Schema `/api/schema/`, Unfold Admin `/admin/`
- **Auth & Users:** `POST /auth/login/`, `POST /auth/refresh/`, `GET|PATCH /auth/me/`, `GET /users/`
- **Dashboard:** `GET /dashboard/summary/`
- **Projects & Tasks:** `CRUD /projects/`, `GET|POST /projects/{id}/tasks/`, `CRUD /tasks/{id}/` (atomic weighted `progress_percent` recalculation)
- **Site Updates, Photos & Comments:** `GET|POST /updates/`, `GET|POST /updates/{id}/photos/` (single or batch multipart + Pillow thumbnails), `GET|POST /updates/{id}/comments/` (`@username` auto-parsing)
- **Attendance:** `GET /attendance/daily/?date=YYYY-MM-DD`, `POST /attendance/bulk-upsert/`, `GET /attendance/monthly-report/?year=YYYY&month=MM`, `GET /attendance/history/`
- **Daily Summary & RTL PDF:** `GET /reports/daily-summary/?date=YYYY-MM-DD&lang=ar|en`, `GET /reports/daily-summary/pdf/?date=YYYY-MM-DD&lang=ar|en`, `POST /reports/daily-summary/send-telegram/`

### Run Automated Backend Test Suite
```powershell
cd backend
.\venv\Scripts\python.exe manage.py test -v 2
```

---

## 2. Flutter Mobile App Setup (`/mobile`)

### Install Dependencies, Generate Localization & Drift Schema
```powershell
cd mobile
flutter pub get
flutter gen-l10n
dart run build_runner build
```

### Run Static Analysis & Automated Tests
```powershell
cd mobile
flutter analyze
flutter test
```

### Build Android APK (Release)
> **Important:** Before building for your factory LAN, if your Windows Server's static LAN IP differs from the default presets (`192.168.1.50`, `192.168.1.10`, `192.168.1.100`, `192.168.0.50`, `10.0.0.50`), add your exact static IP inside `mobile/android/app/src/main/res/xml/network_security_config.xml`.

```powershell
cd mobile
flutter build apk --release
```
Output APK: `mobile/build/app/outputs/flutter-apk/app-release.apk` (install directly on team Android phones — no Play Store required).

### 2-Second Team Onboarding (Smart Dual-URL QR)
1. Sign in as **Engineer** or **Admin** on one phone.
2. Open **Settings -> Show Onboarding QR for Team**.
3. On each technician's phone, open **Login -> Server Settings -> Scan Setup QR** to configure both `lanUrl` and `remoteUrl` and run an automatic Dual-Ping test.

---

## 3. Windows Server Production Deployment (100% Free)
Follow the deployment files inside `backend/deploy/`:
1. **Launch Script:** [`backend/deploy/start_server.bat`](backend/deploy/start_server.bat) — runs `migrate`, `collectstatic`, and starts Waitress on `0.0.0.0:8000` (8 worker threads).
2. **Auto-Start Windows Service (Power-Outage Recovery):** [`backend/deploy/nssm_service_guide.md`](backend/deploy/nssm_service_guide.md).
3. **Free External HTTPS Without a Domain:** [`backend/deploy/setup_tailscale_funnel.md`](backend/deploy/setup_tailscale_funnel.md).

---

## 4. Free Telegram Bot Alerts Setup (Optional)
1. Message `@BotFather` on Telegram -> `/newbot` -> copy the Bot Token into `TELEGRAM_BOT_TOKEN` in `backend/.env`.
2. Add the bot to your factory maintenance Telegram group and obtain the group chat ID (negative integer, e.g., `-1001234567890`) via `https://api.telegram.org/bot<TOKEN>/getUpdates` -> set `TELEGRAM_GROUP_CHAT_ID` in `backend/.env`.
3. Optionally enter each user's personal `telegram_chat_id` in `/admin/` to receive direct `@mention` and comment reply alerts.
4. If `TELEGRAM_BOT_TOKEN` is left blank, notifications silently no-op with zero errors.
