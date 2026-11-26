from collections import defaultdict, deque
from collections.abc import Callable
from threading import Lock
from time import monotonic

from fastapi import Request, status

from app.core.config import settings
from app.core.errors import AppException


class SlidingWindowRateLimiter:
    """Thread-safe in-memory sliding-window rate limiter keyed by endpoint bucket and client IP."""

    def __init__(self) -> None:
        self._hits: dict[tuple[str, str], deque[float]] = defaultdict(deque)
        self._lock = Lock()

    def clear(self) -> None:
        with self._lock:
            self._hits.clear()

    def check(
        self,
        bucket: str,
        client_key: str,
        *,
        max_requests: int,
        window_seconds: int,
    ) -> None:
        now = monotonic()
        cutoff = now - window_seconds
        key = (bucket, client_key)
        with self._lock:
            q = self._hits[key]
            while q and q[0] <= cutoff:
                q.popleft()
            if len(q) >= max_requests:
                raise AppException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many requests. Please wait a moment and try again.",
                    code="rate_limit_exceeded",
                )
            q.append(now)


limiter = SlidingWindowRateLimiter()


def _extract_client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        first = forwarded.split(",")[0].strip()
        if first:
            return first
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


def rate_limit(
    bucket: str,
    *,
    max_requests: int,
    window_seconds: int = 60,
) -> Callable[[Request], None]:
    """Return a FastAPI dependency enforcing sliding-window limits outside test environments."""

    def _dependency(request: Request) -> None:
        if not settings.RATE_LIMIT_ENABLED or settings.ENVIRONMENT.lower() == "test":
            return
        limiter.check(
            bucket,
            _extract_client_ip(request),
            max_requests=max_requests,
            window_seconds=window_seconds,
        )

    return _dependency
