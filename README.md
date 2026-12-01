<div align="center">
  <img src="mobile/assets/images/gymgrid_logo.png" alt="GymGrid Logo" width="110" />
  <h1>GymGrid — Multi-Tenant Gym Management Platform</h1>
  <p>
    A full-stack gym & athletic club operating system built with <strong>Flutter (Android, iOS & Web)</strong> and <strong>FastAPI + PostgreSQL</strong>, styled in the <em>Editorial Volt</em> design system.
  </p>
</div>

---

## Overview

**GymGrid** unifies gym operations, member access, retail POS, and personal coaching into a single multi-tenant platform with strict server-side club isolation. Every club operates independently with its own currency, membership plans, lockers, staff, and analytics.

> **Visual Walkthrough:** See [GymGrid_UI_Showcase.pdf](GymGrid_UI_Showcase.pdf) for a 15-page visual showcase of all 27 screens across Light & Dark modes.

---

## Portals & Features

### 1. Gym Admin Portal
- **Executive Dashboard:** Time-of-day greeting, period-filtered Revenue Hero Card, Urgent Attention alerts (expiring & overdue accounts), 2×2 Metric Pulse, Quick Actions (`Scan QR`, `Enroll Member`, `Record Sale`), and a 7-day Floor Traffic sparkline.
- **Front Desk Check-In:** Camera QR scanner (`GYMGRID:MEMBER:<id>:<gym_id>`) + manual lookup, live on-floor counters, and one-tap check-out.
- **Member Roster & Ledger:** Searchable, status-filtered directory, enrollment modal, plan/locker/trainer assignment, and payment history.
- **Manage Hub & Store POS:**
  - **Plans:** Custom pricing, duration, and active/inactive controls.
  - **Lockers:** 2-column visual locker grid with one-tap assign/release and bulk provisioning.
  - **Payments & Overdue:** Financial ledger, pending cash/bank confirmation, and downloadable **GG-PAY PDF receipts**.
  - **Club Store & Counter POS:** Real-time product inventory, POS checkout with stock deduction, restocking, and order history.
  - **Reports & Expenses:** P&L breakdown (Revenue, Expenses, Net Profit), monthly comparison bars, and CSV revenue export.
  - **Audit Logs & Alerts:** Day-grouped immutable activity timeline and manual reminder sweeps.

### 2. Member Portal
- **Digital Turnstile QR Pass:** High-contrast QR pass with optical glow, live turnstile readiness indicator, term progress bar, and collapsible raw code toggle.
- **Workouts & AI Coach:** Today's focus card (calorie & protein targets, 1-tap workout logging), daily workout log, BMI/streak metrics, and 7-day volume trend sparkline.
- **Club-Locked Plans:** View and renew membership tiers within the member's home gym.
- **Club Shop & Coaches:** Browse and purchase club supplements/gear; browse club trainers, view weekly slots, and book 1-on-1 sessions.

### 3. Trainer Portal
- **Today & Availability:** Live booking availability toggle (`Available for booking`), Next Session hero card, and KPI strip.
- **Bookings Queue:** Status-filtered coaching requests (`Confirm`, `Complete`, `Cancel`).
- **Athletes & Slots:** Assigned athlete roster with progress inspection sheets (streak, BMI, recent workouts) and weekly availability slot management.

---

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile & Web** | Flutter 3, Dart 3, GoRouter, Material UI (`Editorial Volt` Light & Dark themes), `qr_flutter`, `mobile_scanner` |
| **Backend API** | Python 3.11+, FastAPI, SQLAlchemy 2.0, Alembic, Pydantic v2, Uvicorn |
| **Database** | PostgreSQL 16 / Supabase (SQLite supported for local unit tests) |
| **Security & Auth** | Argon2 password hashing (`argon2-cffi`), JWT access + refresh tokens, token versioning, sliding-window rate limiting, strict multi-gym tenant isolation |
| **Automation & Docs** | ReportLab (PDF receipts), APScheduler (24h reminder sweeps), Brevo HTTPS/SMTP email support |

---

## Project Structure

```text
gymgrid_mobile_app/
├── backend/
│   ├── alembic/              # Database schema migrations
│   ├── app/
│   │   ├── api/v1/           # REST endpoints (auth, gyms, members, plans, lockers, payments, store, trainers, fitness, reports, audit)
│   │   ├── core/             # Config, security (Argon2/JWT/OTP), dependencies, rate limiting
│   │   ├── models/           # SQLAlchemy 2.0 ORM models
│   │   ├── schemas/          # Pydantic request/response schemas
│   │   └── services/         # Email (Console/SMTP/Brevo API), PDF receipts, reminders, AI fitness
│   ├── scripts/seed.py       # Demo club & user seeder
│   ├── tests/                # Pytest test suite
│   ├── Dockerfile
│   └── entrypoint.sh
├── mobile/
│   ├── assets/images/        # Bundled GymGrid brand logo
│   ├── lib/
│   │   ├── core/             # AppConfig, theme (VoltColors/Typography/Spacing), shared widgets
│   │   ├── data/             # API client, token storage, models, repositories
│   │   └── ui/               # GoRouter + Auth, Admin, Member, Trainer screens
│   └── test/                 # Widget, accessibility, full-screen & live E2E tests
├── docker-compose.yml
└── GymGrid_UI_Showcase.pdf
```

---

## Quick Start

### 1. Run Backend with Docker
```bash
cp .env.example .env
cp backend/.env.example backend/.env
docker compose up --build
```
- Swagger UI: `http://localhost:8000/docs`
- Health Check: `http://localhost:8000/api/v1/health`

### 2. Run Backend Locally (Without Docker)
```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy .env.example .env

python -m alembic upgrade head
python scripts/seed.py
uvicorn app.main:app --reload --port 8001
```

### 3. Run Flutter App (Mobile / Web)
```powershell
cd mobile
flutter pub get

# Android / iOS (pass --dart-define=API_BASE_URL=... for physical devices or production)
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8001/api/v1

# Web
flutter build web --release --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1
```

---

## Testing & Quality Checks

### Backend
```powershell
cd backend
.\.venv\Scripts\python.exe -m ruff check app tests
.\.venv\Scripts\python.exe -m mypy app
.\.venv\Scripts\python.exe -m pytest -v
```

### Flutter
```powershell
cd mobile
dart analyze lib test
flutter test test/widget_test.dart test/full_screens_test.dart
```

---

## Production Deployment Checklist
1. Set `ENVIRONMENT=production`, `DEBUG=False`, `RUN_SEED=false`, `TRUST_PROXY_HEADERS=True`, and a strong ($\ge 32$-char) `JWT_SECRET_KEY` on your backend host.
2. Configure `DATABASE_URL` (PostgreSQL / Supabase) and `CORS_ORIGINS` for your live web domain.
3. Build Flutter release artifacts with `--dart-define=API_BASE_URL=https://<your-api-domain>/api/v1`, configure Android release keystore signing in `mobile/android/app/build.gradle.kts`, and set `android:usesCleartextTraffic="false"` in `AndroidManifest.xml`.
