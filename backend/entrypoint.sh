#!/usr/bin/env sh
set -eu

alembic upgrade head
if [ "${RUN_SEED:-true}" = "true" ]; then
  python scripts/seed.py
fi

exec uvicorn app.main:app --host 0.0.0.0 --port 8000
