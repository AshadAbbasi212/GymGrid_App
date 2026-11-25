# GymGrid — Complete Project, Database, Deployment & Docker Guide

GymGrid is a full-stack, multi-tenant **Gym & Fitness Studio Management Platform** built with **Next.js 16** (App Router, TypeScript, Tailwind CSS) on the frontend and **FastAPI** (Python 3.11, SQLAlchemy, Alembic, APScheduler) on the backend.

Multiple independent gyms operate inside one shared deployment while keeping every gym's members, membership plans, lockers, attendance, payments, reminders, reports, and audit logs isolated per gym (`gym_id`).

---

## 1. High-Level Architecture

```text
Browser (Member / Gym Admin / Super Admin)
   │
   ▼
Next.js 16 Frontend  (frontend/)
   ├── Auth & Middleware Gate: src/proxy.ts + src/lib/auth-server.ts
   ├── BFF Auth Routes:        /api/auth/{login,register,logout,session}
   └── Backend Proxy Route:    /api/proxy/[...path]  (auto-attaches JWT & refreshes on 401)
   │
   ▼  (HTTP/JSON via BACKEND_INTERNAL_URL)
FastAPI Backend  (backend/)
   ├── REST API v1:            /api/v1/*
   ├── PDF Receipts:           app/services/receipt_service.py
   ├── CSV Reports:            app/api/v1/reports.py
   ├── Audit Trail:            app/services/audit_service.py
   └── Background Scheduler:   APScheduler in app/main.py (due/renewal reminders)
   │
   ▼  (SQLAlchemy ORM via DATABASE_URL)
Database
   ├── Local Dev:  SQLite file -> backend/gymgrid.db
   └── Production: PostgreSQL  -> managed cloud DB or Docker `db` container
```

### How Authentication & Security Work
1. When a user signs in via `/login`, Next.js Server Route [`/api/auth/login`](frontend/src/app/api/auth/login/route.ts) forwards credentials to FastAPI `POST /api/v1/auth/login`.
2. FastAPI verifies the password and returns an HS256 JWT `access_token`, `refresh_token`, and user profile.
3. Next.js stores tokens in **HttpOnly cookies** (never exposed to browser `localStorage`):
   - `gymgrid_access_token`
   - `gymgrid_refresh_token`
   - `gymgrid_role`
4. Every client API request goes through Next.js [`/api/proxy/[...path]`](frontend/src/app/api/proxy/[...path]/route.ts), which reads `gymgrid_access_token`, sends `Authorization: Bearer <token>` to FastAPI, and transparently calls `POST /api/v1/auth/refresh` if the access token expires (`401`).
5. Next.js request middleware [`src/proxy.ts`](frontend/src/proxy.ts) enforces role-based route access before rendering protected pages:
   - `/admin/*` -> `super_admin` only
   - `/gym/*` -> `gym_admin` only
   - `/member/*`, `/onboarding` -> `member` only
   - `/settings` -> any authenticated user
6. Changing password increments `User.token_version`, invalidating previously issued refresh tokens.

---

## 2. User Roles & Every Functionality

GymGrid has three distinct roles defined in `app/models/enums.py` (`UserRole`):

| Role | Primary Workspace | Scope |
| :--- | :--- | :--- |
| **`super_admin`** | `/admin` | Platform-wide: creates/edits gyms, assigns Gym Admins, approves/rejects gym onboarding inquiries |
| **`gym_admin`** | `/gym` | Single-gym scoped (`gym_id`): manages only their assigned facility's members, plans, lockers, check-ins, payments, reminders, reports, and audit logs |
| **`member`** | `/member`, `/onboarding` | Self-service: picks a gym and plan during onboarding, views live pass countdown, assigned locker, visit history, payments/receipts, and switches/renews plans |

---

### A. Public & Auth Pages (No Login Required)

| Route | Purpose & Functionality |
| :--- | :--- |
| `/` | Marketing landing page showcasing GymGrid features, role capabilities, studio editorial UI (stone light `#F6F5F1` / matte charcoal `#101113` / lime-volt `#D9F99D`), and theme switcher. |
| `/gyms` | Public directory (`GET /api/v1/public/gyms`) displaying all active gyms and their active membership plans & pricing. |
| `/about` | Platform overview and architecture philosophy. |
| `/request-gym` | Public gym-owner inquiry form (`POST /api/v1/public/gym-requests`) to request onboarding a new fitness studio onto GymGrid. |
| `/login` | Sign-in portal accepting username or email (`POST /api/auth/login`), automatically routing users to `/admin`, `/gym`, `/member`, or `/onboarding` based on role and membership status. |
| `/register` | Self-service athlete/member sign-up (`POST /api/auth/register`), creating a `member` account and redirecting to `/onboarding`. |

---

### B. Super Admin Portal (`/admin`)

1. **Platform Gyms (`/admin`)**
   - Platform KPIs from `GET /api/v1/dashboard/stats` (total gyms, active gyms, total members, gym admins, pending requests).
   - Search, filter, create (`POST /api/v1/gyms`), edit (`PATCH /api/v1/gyms/{gym_id}`), activate/deactivate, or delete (`DELETE /api/v1/gyms/{gym_id}`) registered gyms.
2. **Gym Administrators (`/admin/gym-admins`)**
   - List (`GET /api/v1/gym-admins`), create (`POST /api/v1/gym-admins`), reassign gym or update status (`PATCH /api/v1/gym-admins/{admin_id}`), or remove (`DELETE /api/v1/gym-admins/{admin_id}`) facility administrators. Each Gym Admin maps one `User` (`gym_admin`) to one `Gym`.
3. **Gym Onboarding Requests (`/admin/requests`)**
   - Review pending/approved/rejected studio applications submitted via `/request-gym` (`GET /api/v1/gym-requests`) and update request status (`PATCH /api/v1/gym-requests/{request_id}`).

---

### C. Gym Admin Portal (`/gym`) — Tenant-Isolated per Facility

Every endpoint below automatically checks the logged-in Gym Admin's `gym_id` and blocks cross-gym access (`403` / `404`).

1. **Facility Dashboard (`/gym`)**
   - Live metrics for that gym only: Active Members, Revenue This Month, Expiring Within 7 Days, Unpaid/Overdue count & balance, Locker Utilization bar (`%` occupied vs available), quick action links, Expiring Members list, and Recent Payments ledger.
2. **Members Directory (`/gym/members` & `/gym/members/[id]`)**
   - Search by name/email/username and filter by status (`active`, `expired`, `expiring_soon`, `inactive`).
   - **Enroll New Member (`POST /api/v1/members`)**: Creates user + member record + initial `start_date`/`end_date` + optional payment + optional locker assignment in one flow.
   - **Member Detail (`/gym/members/[id]`)**:
     - Edit profile/contact details & dates (`PATCH /api/v1/members/{member_id}`)
     - Assign or renew a membership plan (`POST /api/v1/members/{member_id}/assign-plan`) — automatically extends dates and records payment
     - Activate or deactivate access (`POST /api/v1/members/{member_id}/activate`, `/deactivate`)
     - View full member payment history (`GET /api/v1/members/{member_id}/payments`)
     - Delete member (`DELETE /api/v1/members/{member_id}`)
3. **Attendance & Floor Check-In (`/gym/attendance`)**
   - Check members in (`POST /api/v1/attendance/check-in`) and out (`POST /api/v1/attendance/check-out` or `/{record_id}/check-out`).
   - Shows currently active members on the gym floor (`currently_checked_in`) and historical attendance logs (`GET /api/v1/attendance`).
4. **Lockers Management (`/gym/lockers`)**
   - Create locker inventory (`POST /api/v1/lockers`, unique `locker_number` per gym), edit (`PATCH /api/v1/lockers/{locker_id}`), delete (`DELETE /api/v1/lockers/{locker_id}`).
   - Assign an available locker to an active member (`POST /api/v1/lockers/{locker_id}/assign`) or release it (`POST /api/v1/lockers/{locker_id}/unassign`).
5. **Membership Plans (`/gym/plans`)**
   - Create, edit, activate/deactivate, or delete plans (`GET/POST /api/v1/plans`, `GET/PATCH/DELETE /api/v1/plans/{plan_id}`) with price (`>= 0`) and duration in days (`> 0`).
6. **Payments, Overdue Fees & PDF Receipts (`/gym/payments`)**
   - Record manual payments (`POST /api/v1/payments`) via `cash`, `bank`, or `card` with status `paid`, `pending`, or `failed`.
   - Dedicated **Overdue Fees** view (`GET /api/v1/payments/overdue`) highlighting pending/past-due balances so front-desk staff can mark invoices paid (`PATCH /api/v1/payments/{payment_id}`).
   - **PDF Receipt Generation (`GET /api/v1/payments/{payment_id}/receipt`)**: Generates and downloads `gymgrid-receipt-{id}.pdf` with receipt ID `GG-PAY-{id:06d}`, member info, gym info, payment method, amount, and date.
7. **Reminders & Background Automation (`/gym/reminders`)**
   - View sent reminder logs (`GET /api/v1/reminders`) filtered by `expiring_soon` or `overdue_fee`.
   - Manually trigger a reminder pass (`POST /api/v1/reminders/run`) or let APScheduler in `backend/app/main.py` run automatically every `REMINDER_INTERVAL_HOURS` (default `24h`).
   - Sends via `EMAIL_BACKEND=console` (development logging) or SMTP (`EMAIL_BACKEND=smtp`) when configured.
8. **Revenue Analytics & CSV Exports (`/gym/reports`)**
   - Monthly revenue breakdown and active plan adoption (`GET /api/v1/reports/monthly`).
   - Downloadable CSV reports:
     - `GET /api/v1/reports/export/revenue.csv` (`gymgrid-revenue-report.csv`)
     - `GET /api/v1/reports/export/members.csv` (`gymgrid-members-report.csv`)
9. **Audit Logs (`/gym/audit-logs`)**
   - Immutable activity history (`GET /api/v1/audit-logs`) recording who changed what (`actor_username`, `entity_type`, `entity_id`, `action`, `summary`, `changes_json`, timestamp).

---

### D. Member Portal (`/onboarding`, `/member`, `/member/change-plan`) & Settings (`/settings`)

- **`/onboarding`**: For newly registered `member` accounts without a membership yet — lets them browse active gyms, pick a plan, select a payment method, and enroll (`POST /api/v1/member/me/onboard`).
- **`/member`**: Digital membership pass showing gym, active plan, `days_remaining`, active/expired badge, assigned locker (`GET /api/v1/member/me/locker` included in `/me`), recent floor check-ins (`/me/attendance`), and personal payment history (`/me/payments`) with PDF receipt downloads.
- **`/member/change-plan`**: Lets a member renew, switch tiers at their current gym, or transfer to another participating GymGrid facility (`POST /api/v1/member/me/change-plan`).
- **`/settings`**: Shared across all 3 roles — update first/last name, phone, address (`PATCH /api/v1/auth/me`) and change account password (`POST /api/v1/auth/change-password`).

---

## 3. Complete Backend REST API Summary (`/api/v1`)

- **Health**: `GET /api/v1/health`
- **Auth**: `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout`, `GET /auth/me`, `PATCH /auth/me`, `POST /auth/change-password`
- **Public**: `GET /public/gyms`, `POST /public/gym-requests`
- **Dashboard**: `GET /dashboard/stats`
- **Super Admin**: `GET|POST /gyms`, `GET|PATCH|DELETE /gyms/{gym_id}`, `GET|POST /gym-admins`, `PATCH|DELETE /gym-admins/{admin_id}`, `GET /gym-requests`, `PATCH /gym-requests/{request_id}`
- **Plans**: `GET|POST /plans`, `GET|PATCH|DELETE /plans/{plan_id}`
- **Members**: `GET|POST /members`, `GET|PATCH|DELETE /members/{member_id}`, `POST /members/{member_id}/assign-plan`, `/activate`, `/deactivate`, `GET /members/{member_id}/payments`
- **Payments**: `GET /payments/overdue`, `GET|POST /payments`, `GET|PATCH /payments/{payment_id}`, `GET /payments/{payment_id}/receipt`
- **Lockers**: `GET|POST /lockers`, `PATCH|DELETE /lockers/{locker_id}`, `POST /lockers/{locker_id}/assign`, `/unassign`
- **Attendance**: `GET /attendance`, `POST /attendance/check-in`, `POST /attendance/check-out`, `POST /attendance/{record_id}/check-out`
- **Member Portal**: `GET /member/me`, `POST /member/me/onboard`, `POST /member/me/change-plan`, `GET /member/me/payments`, `GET /member/me/locker`, `GET /member/me/attendance`
- **Reminders, Reports & Audit**: `GET /reminders`, `POST /reminders/run`, `GET /reports/monthly`, `GET /reports/export/revenue.csv`, `GET /reports/export/members.csv`, `GET /audit-logs`

---

## 4. Where Is the Database & What Tables Does It Have?

### Current Local Location
Right now on your computer, the database is a single **SQLite file**:
- Path: `backend/gymgrid.db`
- Configured in `backend/.env` via:
  ```env
  DATABASE_URL=sqlite:///./gymgrid.db
  ```
- Note: `.gitignore` ignores `*.db`, `*.sqlite3`, and `.env` so local dev data and secrets are **not** pushed to GitHub.

### Schema (11 Tables Managed by Alembic)
Schema migrations live in `backend/alembic/versions/` and run via `alembic upgrade head`:
1. `users` — accounts, hashed passwords, roles (`super_admin`, `gym_admin`, `member`), `token_version`
2. `gyms` — fitness studio locations (`name`, `address`, `contact_number`, `is_active`)
3. `gym_admins` — maps `user_id` (unique) to `gym_id`
4. `gym_requests` — onboarding requests submitted from `/request-gym`
5. `membership_plans` — per-gym pricing tiers (`price`, `duration_in_days`, `is_active`)
6. `members` — maps `user_id` (unique) -> `gym_id` + `membership_plan_id` + `start_date`/`end_date`
7. `lockers` — physical lockers per gym (`(gym_id, locker_number)` unique, `assigned_member_id`)
8. `payments` — billing transactions (`amount`, `payment_date`, `due_date`, `payment_method`, `status`)
9. `attendance_records` — daily check-in/check-out timestamps per member and gym
10. `reminder_logs` — log of `expiring_soon` and `overdue_fee` notifications sent
11. `audit_logs` — change history per actor, entity, and gym

---

## 5. How It Works When Pushed to GitHub & Deployed on Vercel for Every Client

### Important Clarification About "Vercel Frontend Only"
If you push this repository to GitHub and connect **only `frontend/`** to Vercel:
- Vercel will build and serve the Next.js website UI publicly (`https://your-app.vercel.app`).
- **However**, Vercel **does NOT run your Python FastAPI server**, **cannot reach `http://127.0.0.1:8000` on your personal laptop**, and **serverless Vercel functions do NOT keep a persistent local SQLite (`gymgrid.db`) file**.
- Without a deployed backend + database, visitors opening the Vercel site would see `502` / API unavailable errors whenever they try to log in, register, load gyms, or submit forms.

### How to Make It Work Live for Every Person (Production Setup)
To make **one public website** that works for **every user, gym owner, and client anywhere in the world** (while clients **only ever see and use the Vercel website URL**), deploy the 3 parts together:

```text
Any User / Client anywhere
   │  visits https://gymgrid.vercel.app
   ▼
1. Vercel (Frontend — Next.js `frontend/` directory)
   │  BACKEND_INTERNAL_URL=https://api.yourdomain.com
   │  COOKIE_SECURE=true
   │  JWT_SECRET_KEY=<same long secret as backend>
   ▼
2. Backend Host (Railway / Render / Fly.io / VPS — Python `backend/` directory)
   │  Runs `alembic upgrade head` + Uvicorn on FastAPI
   │  CORS_ORIGINS=["https://gymgrid.vercel.app"]
   │  DATABASE_URL=postgresql+psycopg://user:pass@postgres-host:5432/gymgrid
   ▼
3. Managed PostgreSQL Database (Neon / Supabase / Railway Postgres / AWS RDS)
      Single shared database storing all gyms, admins, members, lockers & payments
```

### How It Behaves for Every Person Using the Website
- **Everyone shares the same live PostgreSQL database** (not separate databases per visitor):
  - When **Visitor 1** submits a studio inquiry at `/request-gym`, it is written to `gym_requests` in PostgreSQL.
  - When **You (Super Admin)** open `/admin` on the Vercel site, you see that request, create the gym + Gym Admin login, and hand those credentials to the gym owner.
  - When **Gym Owner A** signs into `/gym`, FastAPI filters every query by Gym A's `gym_id` — they only see Gym A's members, revenue, lockers, and attendance, never Gym B's.
  - When **Any Athlete/Member** anywhere opens `/register` on the Vercel site, creates an account, and picks a gym on `/onboarding`, they get their live digital pass immediately and appear in that gym's member roster.
- **Clients never need GitHub, Python, FastAPI, or Docker** — they only open the Vercel website URL in their browser.

### Minimum Environment Variables Required in Production
- **On Backend Host (`backend/`)**:
  - `ENVIRONMENT=production`
  - `DEBUG=False`
  - `DATABASE_URL=postgresql+psycopg://...` (your managed Postgres URL)
  - `JWT_SECRET_KEY=<long random 64-char secret>`
  - `CORS_ORIGINS=["https://your-site.vercel.app"]`
  - `ENABLE_SCHEDULER=True`
- **On Vercel (`frontend/` Root Directory)**:
  - `BACKEND_INTERNAL_URL=https://your-backend-domain`
  - `NEXT_PUBLIC_API_URL=https://your-backend-domain`
  - `JWT_SECRET_KEY=<exact same secret as backend>`
  - `COOKIE_SECURE=true`

> **Production reminder:** Run `python scripts/seed.py` only for initial demo setup (or create your Super Admin once and immediately change the seeded password `SuperAdmin123!` via `/settings`).

---

## 6. What Docker Does (and How GymGrid Uses It)

### What Docker Is in Simple Terms
Normally, running an app requires installing the exact right versions of PostgreSQL, Python (`3.11`), pip dependencies, Node.js (`22`), and npm packages on every computer or server.

**Docker** packages each service together with its exact runtime, libraries, and startup commands into an isolated **container**, so the entire app runs identically on Windows, macOS, Linux, or any cloud server with a single command (`docker compose up --build`).

### The 3 Containers in [`docker-compose.yml`](docker-compose.yml)

1. **`db` (`postgres:16-alpine`)**
   - Runs a real PostgreSQL 16 database server inside a container.
   - Attaches a persistent named volume (`pgdata:/var/lib/postgresql/data`) so database records survive container restarts.
   - Exposes a `pg_isready` healthcheck so the backend waits until Postgres is ready before booting.
2. **`backend` (`backend/Dockerfile` + `backend/entrypoint.sh`)**
   - Starts from `python:3.11-slim`, installs `backend/requirements.txt`, copies the backend code, and runs `entrypoint.sh`:
     1. `alembic upgrade head` (creates/updates all 11 database tables in Postgres)
     2. `python scripts/seed.py` (when `RUN_SEED=true`, inserts sample data idempotently)
     3. `uvicorn app.main:app --host 0.0.0.0 --port 8000` (starts the FastAPI API + reminder scheduler)
3. **`frontend` (`frontend/Dockerfile`)**
   - Uses a multi-stage `node:22-alpine` build:
     - `deps`: installs exact `package-lock.json` packages (`npm ci`)
     - `builder`: runs `npm run build` using Next.js `output: "standalone"`
     - `runner`: runs lightweight production `node server.js` as a non-root user (`nextjs`) on port `3000`, talking to `http://backend:8000` over Docker's private internal network.

### When Do You Actually Use Docker?
- **Local all-in-one startup**: Run `docker compose up --build` to launch Postgres + FastAPI + Next.js together without managing Python `.venv` or local Postgres manually.
- **Deploying the backend to the cloud**: Platforms like Railway, Render, Fly.io, DigitalOcean, or a VPS can build [`backend/Dockerfile`](backend/Dockerfile) directly to run FastAPI + Alembic migrations automatically on every push.
- **Not needed on Vercel**: Vercel builds `frontend/` directly from your Next.js source code, so Vercel ignores `frontend/Dockerfile` and hosts the frontend natively.
