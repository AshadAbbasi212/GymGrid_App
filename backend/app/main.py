import logging
from collections.abc import AsyncIterator, Awaitable, Callable
from contextlib import asynccontextmanager

from apscheduler.schedulers.background import BackgroundScheduler
from fastapi import FastAPI, HTTPException, Request, Response, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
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
    is_prod = settings.ENVIRONMENT.lower() == "production" or not settings.DEBUG
    app = FastAPI(
        title=settings.APP_NAME,
        version="0.2.0",
        openapi_url=None if is_prod else f"{settings.API_V1_PREFIX}/openapi.json",
        docs_url=None if is_prod else "/docs",
        redoc_url=None if is_prod else "/redoc",
        lifespan=lifespan,
    )

    @app.middleware("http")
    async def add_security_headers(
        request: Request,
        call_next: Callable[[Request], Awaitable[Response]],
    ) -> Response:
        response = await call_next(request)
        response.headers.setdefault("X-Content-Type-Options", "nosniff")
        response.headers.setdefault("X-Frame-Options", "DENY")
        response.headers.setdefault("Referrer-Policy", "strict-origin-when-cross-origin")
        response.headers.setdefault(
            "Permissions-Policy", "camera=(self), microphone=(), geolocation=()"
        )
        if request.url.path.startswith(settings.API_V1_PREFIX):
            response.headers.setdefault("Cache-Control", "no-store")
        if is_prod:
            response.headers.setdefault(
                "Strict-Transport-Security", "max-age=31536000; includeSubDomains"
            )
        return response

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept"],
        expose_headers=["Content-Disposition"],
    )

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(_request: Request, exc: Exception) -> JSONResponse:
        logger.exception("Unhandled server exception: %s", exc)
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content={
                "detail": "An unexpected internal error occurred.",
                "code": "internal_error",
            },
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
