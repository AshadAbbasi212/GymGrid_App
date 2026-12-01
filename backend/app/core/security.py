import hashlib
import hmac
import secrets
import uuid
from datetime import UTC, datetime, timedelta
from typing import Any, Literal

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError

from app.core.config import settings

_password_hasher = PasswordHasher()


def validate_password_strength(password: str) -> str:
    """Enforce baseline complexity rules (8-128 chars, upper, lower, digit)."""
    if not password or not password.strip() or len(password) < 8 or len(password) > 128:
        raise ValueError("Password must be between 8 and 128 characters.")
    has_upper = any(c.isupper() for c in password)
    has_lower = any(c.islower() for c in password)
    has_digit = any(c.isdigit() for c in password)
    if not (has_upper and has_lower and has_digit):
        raise ValueError(
            "Password must include at least one uppercase letter, "
            "one lowercase letter, and one number."
        )
    return password


def hash_password(password: str) -> str:
    return _password_hasher.hash(password)


def verify_password(plain_password: str, hashed_password: str) -> tuple[bool, bool]:
    """Return (is_valid, needs_rehash)."""
    try:
        valid = _password_hasher.verify(hashed_password, plain_password)
        return (valid, _password_hasher.check_needs_rehash(hashed_password))
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return (False, False)


def create_access_token(
    user_id: int,
    role: str,
    token_version: int,
    gym_id: int | None = None,
) -> str:
    now = datetime.now(UTC)
    expire = now + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    payload: dict[str, Any] = {
        "sub": str(user_id),
        "role": role,
        "tv": token_version,
        "type": "access",
        "iat": int(now.timestamp()),
        "exp": int(expire.timestamp()),
        "jti": str(uuid.uuid4()),
    }
    if gym_id is not None:
        payload["gym_id"] = gym_id
    return jwt.encode(payload, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)


def create_refresh_token(user_id: int, token_version: int, role: str | None = None) -> str:
    now = datetime.now(UTC)
    expire = now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
    payload: dict[str, Any] = {
        "sub": str(user_id),
        "tv": token_version,
        "type": "refresh",
        "iat": int(now.timestamp()),
        "exp": int(expire.timestamp()),
        "jti": str(uuid.uuid4()),
    }
    if role is not None:
        payload["role"] = role
    return jwt.encode(payload, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)


def create_password_reset_token(user_id: int, token_version: int) -> str:
    """Issue a short-lived single-use token invalidated once token_version increments."""
    now = datetime.now(UTC)
    expire = now + timedelta(minutes=settings.PASSWORD_RESET_EXPIRE_MINUTES)
    payload: dict[str, Any] = {
        "sub": str(user_id),
        "tv": token_version,
        "type": "password_reset",
        "iat": int(now.timestamp()),
        "exp": int(expire.timestamp()),
        "jti": str(uuid.uuid4()),
    }
    return jwt.encode(payload, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)


def decode_token(
    token: str,
    expected_type: Literal["access", "refresh", "password_reset"],
) -> dict[str, Any]:
    payload = jwt.decode(
        token,
        settings.JWT_SECRET_KEY,
        algorithms=[settings.JWT_ALGORITHM],
    )
    if payload.get("type") != expected_type:
        raise jwt.InvalidTokenError("Unexpected token type")
    return dict(payload)


def generate_numeric_otp(length: int = 5) -> str:
    """Generate a cryptographically random zero-padded numeric OTP code."""
    return f"{secrets.randbelow(10**length):0{length}d}"


def hash_reset_otp(user_id: int, code: str) -> str:
    """Hash a numeric reset OTP bound to the user ID using HMAC-SHA256."""
    msg = f"{user_id}:{code.strip()}".encode()
    return hmac.new(settings.JWT_SECRET_KEY.encode(), msg, hashlib.sha256).hexdigest()


def verify_reset_otp(user_id: int, code: str, expected_hash: str) -> bool:
    """Constant-time verification of a numeric reset OTP against its stored HMAC."""
    candidate = hash_reset_otp(user_id, code)
    return hmac.compare_digest(candidate, expected_hash)
