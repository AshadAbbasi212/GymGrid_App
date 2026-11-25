import logging
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from apscheduler.schedulers.background import BackgroundScheduler
from fastapi import FastAPI, HTTPException
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.exc import IntegrityError

from app.api.v1.router import api_router
from app.core.config import settings
from app.core.errors import (
    AppException,
    app_exception_handler,
    http_exception_handler,
    integrity_exception_handler,
    validation_exception_handler,
)
from app.db.session import SessionLocal
from app.services.reminder_service import run_due_and_renewal_reminders

logger = logging.getLogger("gymgrid.scheduler")


def _scheduled_reminder_job() -> None:
    try:
        with SessionLocal() as db:
            summary = run_due_and_renewal_reminders(db)
            logger.info("Scheduled reminder run complete: %s", summary.model_dump())
    except Exception:
        logger.exception("Scheduled reminder job failed")


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    scheduler: BackgroundScheduler | None = None
    if settings.ENABLE_SCHEDULER and settings.ENVIRONMENT.lower() != "test":
        scheduler = BackgroundScheduler()
        scheduler.add_job(
            _scheduled_reminder_job,
            "interval",
            hours=max(1, settings.REMINDER_INTERVAL_HOURS),
            id="gymgrid_due_reminders",
            replace_existing=True,
        )
        scheduler.start()
        logger.info(
            "Reminder scheduler started (interval=%sh)",
            max(1, settings.REMINDER_INTERVAL_HOURS),
        )
    try:
        yield
    finally:
        if scheduler is not None:
            scheduler.shutdown(wait=False)


def create_app() -> FastAPI:
    app = FastAPI(
        title=settings.APP_NAME,
        version="0.2.0",
        openapi_url=f"{settings.API_V1_PREFIX}/openapi.json",
        docs_url="/docs",
        redoc_url="/redoc",
        lifespan=lifespan,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    app.add_exception_handler(AppException, app_exception_handler)  # type: ignore[arg-type]
    app.add_exception_handler(HTTPException, http_exception_handler)  # type: ignore[arg-type]
    app.add_exception_handler(
        RequestValidationError,
        validation_exception_handler,  # type: ignore[arg-type]
    )
    app.add_exception_handler(IntegrityError, integrity_exception_handler)  # type: ignore[arg-type]

    app.include_router(api_router, prefix=settings.API_V1_PREFIX)
    return app


app = create_app()
