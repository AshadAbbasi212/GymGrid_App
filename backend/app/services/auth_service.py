from fastapi import status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.errors import AppException
from app.core.rate_limit import limiter
from app.core.security import (
    create_access_token,
    create_refresh_token,
    hash_password,
    verify_password,
)
from app.models.enums import UserRole
from app.models.gym import GymAdmin
from app.models.user import User
from app.schemas.auth import TokenResponse
from app.services.serializers import serialize_user


def build_token_response(user: User, db: Session) -> TokenResponse:
    gym_id: int | None = None
    if user.role == UserRole.GYM_ADMIN:
        gym_id = db.scalar(select(GymAdmin.gym_id).where(GymAdmin.user_id == user.id))

    access_token = create_access_token(
        user_id=user.id,
        role=user.role.value,
        token_version=user.token_version,
        gym_id=gym_id,
    )
    refresh_token = create_refresh_token(
        user_id=user.id,
        token_version=user.token_version,
        role=user.role.value,
    )
    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        token_type="bearer",
        expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
        user=serialize_user(user, db=db),
    )


def authenticate_user(db: Session, username_or_email: str, password: str) -> User:
    identifier = username_or_email.strip()
    account_key = identifier.lower()
    enforce_account_limit = settings.RATE_LIMIT_ENABLED and settings.ENVIRONMENT.lower() != "test"
    if enforce_account_limit:
        limiter.assert_not_limited(
            "auth_login_failed",
            account_key,
            max_requests=10,
            window_seconds=300,
            detail="Too many failed login attempts for this account. Please wait 5 minutes.",
        )

    user = db.scalar(
        select(User).where(
            or_(User.username == identifier, User.email == account_key)
        )
    )
    if user is None:
        if enforce_account_limit:
            limiter.record_hit("auth_login_failed", account_key, window_seconds=300)
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username/email or password.",
            code="invalid_credentials",
        )

    is_valid, needs_rehash = verify_password(password, user.hashed_password)
    if not is_valid:
        if enforce_account_limit:
            limiter.record_hit("auth_login_failed", account_key, window_seconds=300)
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username/email or password.",
            code="invalid_credentials",
        )
    if not user.is_active:
        raise AppException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="User account is inactive.",
            code="inactive_user",
        )

    if enforce_account_limit:
        limiter.clear_key("auth_login_failed", account_key)

    if needs_rehash:
        user.hashed_password = hash_password(password)
        db.add(user)
        db.commit()
        db.refresh(user)

    return user
