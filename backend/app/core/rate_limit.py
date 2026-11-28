from collections import defaultdict, deque
from collections.abc import Callable
from threading import Lock
from time import monotonic

from fastapi import Request, status

from app.core.config import settings
from app.core.errors import AppException

MAX_TRACKED_KEYS = 10000


class SlidingWindowRateLimiter:
    """Thread-safe in-memory sliding-window rate limiter with bounded memory."""

    def __init__(self) -> None:
        self._hits: dict[tuple[str, str], deque[float]] = defaultdict(deque)
        self._lock = Lock()

    def clear(self) -> None:
        with self._lock:
            self._hits.clear()

    def clear_key(self, bucket: str, client_key: str) -> None:
        with self._lock:
            self._hits.pop((bucket, client_key), None)

    def _evict_expired(self, q: deque[float], cutoff: float) -> None:
        while q and q[0] <= cutoff:
            q.popleft()

    def _prune_stale_buckets(self, now: float, max_window: int) -> None:
        if len(self._hits) < MAX_TRACKED_KEYS:
            return
        cutoff = now - max(60, max_window)
        stale = [k for k, q in self._hits.items() if not q or q[-1] <= cutoff]
        for k in stale:
            del self._hits[k]
        # Hard cap fallback if active attackers flood unique keys inside the window
        if len(self._hits) >= MAX_TRACKED_KEYS:
            excess = len(self._hits) - (MAX_TRACKED_KEYS // 2)
            for k in list(self._hits.keys())[:excess]:
                del self._hits[k]

    def assert_not_limited(
        self,
        bucket: str,
        client_key: str,
        *,
        max_requests: int,
        window_seconds: int,
        detail: str = "Too many requests. Please wait a moment and try again.",
    ) -> None:
        now = monotonic()
        cutoff = now - window_seconds
        key = (bucket, client_key)
        with self._lock:
            q = self._hits.get(key)
            if q is None:
                return
            self._evict_expired(q, cutoff)
            if not q:
                del self._hits[key]
                return
            if len(q) >= max_requests:
                raise AppException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=detail,
                    code="rate_limit_exceeded",
                )

    def record_hit(self, bucket: str, client_key: str, *, window_seconds: int) -> None:
        now = monotonic()
        cutoff = now - window_seconds
        key = (bucket, client_key)
        with self._lock:
            self._prune_stale_buckets(now, window_seconds)
            q = self._hits[key]
            self._evict_expired(q, cutoff)
            q.append(now)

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
            self._prune_stale_buckets(now, window_seconds)
            q = self._hits[key]
            self._evict_expired(q, cutoff)
            if len(q) >= max_requests:
                raise AppException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many requests. Please wait a moment and try again.",
                    code="rate_limit_exceeded",
                )
            q.append(now)


limiter = SlidingWindowRateLimiter()


def _extract_client_ip(request: Request) -> str:
    if settings.TRUST_PROXY_HEADERS:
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
