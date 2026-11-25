# GymGrid — Multi-Gym Management Platform

A full-stack multi-tenant gym and athletic club management platform built with **FastAPI**, **SQLAlchemy 2.0**, **Alembic**, and **Next.js (App Router + TypeScript + Tailwind CSS)**.

---

## Architecture Overview

- **`backend/`** — Python 3.11+ FastAPI REST API (`/api/v1`), Argon2 password hashing, JWT access + refresh tokens, role-based access control (`super_admin`, `gym_admin`, `member`), strict server-side multi-gym tenant isolation, Alembic migrations, PDF receipts (`reportlab`), scheduled reminders (`APScheduler` + pluggable console/SMTP email), attendance tracking, CSV reporting, audit logs, and pytest suite.
- **`frontend/`** — Next.js App Router + TypeScript + Tailwind CSS, TanStack Query, React Hook Form + Zod, OpenAPI-generated types (`openapi-typescript`), httpOnly cookie BFF authentication (`/api/auth/*` and `/api/proxy/*`), Next.js `proxy.ts` route protection, and light/dark theme toggle.
- **`docker-compose.yml`** — Orchestrates `db` (PostgreSQL 16), `backend` (FastAPI + Uvicorn), and `frontend` (Next.js standalone server).

---

## Environment Variables

Copy the `.env.example` files before customizing for production:

- Root (Docker Compose): `.env.example` -> `.env`
  - `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`
  - `JWT_SECRET_KEY` (must be >= 32 random chars when `ENVIRONMENT=production`)
  - `RUN_SEED` (`true` to auto-seed demo data on container startup)
  - `COOKIE_SECURE` (`false` for `http://localhost:3000`, `true` behind HTTPS)
- Backend (`backend/.env.example` -> `backend/.env`):
  - `DATABASE_URL` (`sqlite:///./gymgrid.db` locally or `postgresql+psycopg://...`)
  - `JWT_SECRET_KEY`, `ACCESS_TOKEN_EXPIRE_MINUTES`, `REFRESH_TOKEN_EXPIRE_DAYS`
  - `CORS_ORIGINS`
- Frontend (`frontend/.env.example` -> `frontend/.env.local`):
  - `BACKEND_INTERNAL_URL` (`http://127.0.0.1:8000` locally, `http://backend:8000` in Docker)
  - `NEXT_PUBLIC_API_URL`
  - `JWT_SECRET_KEY` (must match backend so `src/proxy.ts` can verify JWTs at the edge)

---

## Running with Docker

```bash
cp .env.example .env
cp backend/.env.example backend/.env
cp frontend/.env.example frontend/.env.local

docker compose up --build
```

Services started:
- Web App: `http://localhost:3000`
- FastAPI Docs (Swagger UI): `http://localhost:8000/docs`
- PostgreSQL: `localhost:5432`

Database migrations (`alembic upgrade head`) and seed data (`python scripts/seed.py`) run automatically when the `backend` container boots.

---

## Running Locally Without Docker

### 1. Backend

```bash
cd backend
python -m venv .venv

# Windows PowerShell:
.\.venv\Scripts\Activate.ps1
# macOS/Linux:
# source .venv/bin/activate

pip install -r requirements.txt
cp .env.example .env

alembic upgrade head
python scripts/seed.py
uvicorn app.main:app --reload --port 8000
```

### 2. Frontend

```bash
cd frontend
cp .env.example .env.local
npm install
npm run dev
```

Open `http://localhost:3000`.

---

## Seeded Demo Credentials

Running `scripts/seed.py` creates:

| Role | Username | Password | Scope |
|---|---|---|---|
| Super Admin | `superadmin` | `SuperAdmin123!` | Platform-wide |
| Gym Admin | `admin_ironpeak` | `GymAdmin123!` | Iron Peak Fitness |
| Gym Admin | `admin_urbancore` | `GymAdmin123!` | Urban Core Gym |
| Member | `alex_member` | `Member123!` | Iron Peak Fitness |
| Member | `sara_member` | `Member123!` | Iron Peak Fitness (expiring soon) |

---

## Running Tests & Quality Checks

### Backend

```bash
cd backend
.\.venv\Scripts\pytest.exe -v
.\.venv\Scripts\ruff.exe check app tests scripts
```

### Frontend

```bash
cd frontend
npm run lint
npm run build
```
