from collections.abc import Callable
from typing import Annotated

import jwt
from fastapi import Depends, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import AppException
from app.core.security import decode_token
from app.db.session import get_db
from app.models.enums import UserRole
from app.models.gym import GymAdmin
from app.models.user import User

bearer_scheme = HTTPBearer(auto_error=False)


def _extract_token(
    request: Request,
    credentials: HTTPAuthorizationCredentials | None,
) -> str | None:
    if credentials and credentials.credentials:
        return credentials.credentials
    cookie_token = request.cookies.get("gymgrid_access_token")
    if cookie_token:
        return cookie_token
    return None


def get_current_user(
    request: Request,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer_scheme)],
    db: Annotated[Session, Depends(get_db)],
) -> User:
    token = _extract_token(request, credentials)
    if not token:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication credentials were not provided.",
            code="not_authenticated",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        payload = decode_token(token, expected_type="access")
        user_id = int(payload["sub"])
        token_version = int(payload["tv"])
    except (jwt.PyJWTError, KeyError, ValueError) as exc:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired access token.",
            code="invalid_token",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    user = db.get(User, user_id)
    if user is None or not user.is_active:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User account not found or inactive.",
            code="inactive_user",
            headers={"WWW-Authenticate": "Bearer"},
        )
    if user.token_version != token_version:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token has been revoked.",
            code="token_revoked",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return user


def require_role(*roles: UserRole | str) -> Callable[[User], User]:
    allowed = {r.value if isinstance(r, UserRole) else r for r in roles}

    def _role_checker(current_user: Annotated[User, Depends(get_current_user)]) -> User:
        if current_user.role.value not in allowed:
            raise AppException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You do not have permission to perform this action.",
                code="forbidden",
            )
        return current_user

    return _role_checker


def get_gym_admin_gym_id(user: User, db: Session) -> int:
    stmt = select(GymAdmin.gym_id).where(GymAdmin.user_id == user.id)
    gym_id = db.scalar(stmt)
    if gym_id is None:
        raise AppException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Gym admin account is not assigned to any gym.",
            code="gym_admin_unassigned",
        )
    return gym_id


def resolve_scoped_gym_id(
    user: User,
    db: Session,
    requested_gym_id: int | None = None,
) -> int | None:
    if user.role == UserRole.SUPER_ADMIN:
        return requested_gym_id
    if user.role == UserRole.GYM_ADMIN:
        admin_gym_id = get_gym_admin_gym_id(user, db)
        if requested_gym_id is not None and requested_gym_id != admin_gym_id:
            raise AppException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied for another gym's resources.",
                code="cross_gym_forbidden",
            )
        return admin_gym_id
    raise AppException(
        status_code=status.HTTP_403_FORBIDDEN,
        detail="You do not have permission to access gym resources.",
        code="forbidden",
    )


def assert_gym_access(user: User, db: Session, target_gym_id: int) -> None:
    if user.role == UserRole.SUPER_ADMIN:
        return
    if user.role == UserRole.GYM_ADMIN:
        admin_gym_id = get_gym_admin_gym_id(user, db)
        if admin_gym_id != target_gym_id:
            raise AppException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied for another gym's resources.",
                code="cross_gym_forbidden",
            )
        return
    raise AppException(
        status_code=status.HTTP_403_FORBIDDEN,
        detail="You do not have permission to access this gym resource.",
        code="forbidden",
    )
