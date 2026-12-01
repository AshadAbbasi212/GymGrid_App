# from datetime import UTC, datetime, timedelta
from typing import Annotated

import jwt
from fastapi import APIRouter, Body, Depends, Request, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

# from sqlalchemy import or_
# from app.core.config import settings
from app.core.dependencies import get_current_user
from app.core.errors import AppException
from app.core.rate_limit import rate_limit
from app.core.security import (
    decode_token,
    # generate_numeric_otp,
    hash_password,
    # hash_reset_otp,
    verify_password,
    # verify_reset_otp,
)
from app.db.session import get_db
from app.models.enums import UserRole
from app.models.user import User
from app.schemas.auth import (
    ChangePasswordRequest,
    # ForgotPasswordRequest,
    # ForgotPasswordResponse,
    LoginRequest,
    ProfileUpdateRequest,
    RefreshRequest,
    RegisterRequest,
    # ResetPasswordRequest,
    TokenResponse,
    UserRead,
)
from app.schemas.common import MessageResponse
from app.services.auth_service import authenticate_user, build_token_response

# from app.services.email_service import get_email_backend
from app.services.serializers import serialize_user

router = APIRouter(prefix="/auth", tags=["Authentication"])


@router.post(
    "/register",
    response_model=TokenResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(rate_limit("auth_register", max_requests=10, window_seconds=60))],
)
def register(
    payload: RegisterRequest,
    db: Annotated[Session, Depends(get_db)],
) -> TokenResponse:
    username = payload.username.strip()
    email = payload.email.lower().strip()

    if db.scalar(select(User.id).where(func.lower(User.username) == username.lower())) is not None:
        raise AppException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Username is already taken.",
            code="username_exists",
        )
    if db.scalar(select(User.id).where(User.email == email)) is not None:
        raise AppException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Email address is already registered.",
            code="email_exists",
        )

    user = User(
        username=username,
        email=email,
        hashed_password=hash_password(payload.password),
        first_name=payload.first_name.strip(),
        last_name=payload.last_name.strip(),
        role=UserRole.GYM_ADMIN,
        phone=payload.phone.strip(),
        address=payload.address.strip(),
        is_active=True,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return build_token_response(user, db)


@router.post(
    "/login",
    response_model=TokenResponse,
    dependencies=[Depends(rate_limit("auth_login", max_requests=20, window_seconds=60))],
)
def login(
    payload: LoginRequest,
    db: Annotated[Session, Depends(get_db)],
) -> TokenResponse:
    user = authenticate_user(db, payload.username, payload.password)
    return build_token_response(user, db)


@router.post(
    "/refresh",
    response_model=TokenResponse,
    dependencies=[Depends(rate_limit("auth_refresh", max_requests=30, window_seconds=60))],
)
def refresh_tokens(
    request: Request,
    db: Annotated[Session, Depends(get_db)],
    payload: Annotated[RefreshRequest | None, Body()] = None,
) -> TokenResponse:
    token = payload.refresh_token if payload else request.cookies.get("gymgrid_refresh_token")
    if not token:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token was not provided.",
            code="missing_refresh_token",
        )

    try:
        decoded = decode_token(token, expected_type="refresh")
        user_id = int(decoded["sub"])
        token_version = int(decoded["tv"])
    except (jwt.PyJWTError, KeyError, ValueError) as exc:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired refresh token.",
            code="invalid_refresh_token",
        ) from exc

    user = db.get(User, user_id)
    if user is None or not user.is_active or user.token_version != token_version:
        raise AppException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token has been revoked or user is inactive.",
            code="revoked_refresh_token",
        )

    return build_token_response(user, db)


@router.post("/logout", response_model=MessageResponse)
def logout(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    current_user.token_version += 1
    db.add(current_user)
    db.commit()
    return MessageResponse(message="Logged out successfully.")


@router.get("/me", response_model=UserRead)
def get_me(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> UserRead:
    return serialize_user(current_user, db=db)


@router.patch("/me", response_model=UserRead)
def update_me(
    payload: ProfileUpdateRequest,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> UserRead:
    if payload.first_name is not None:
        current_user.first_name = payload.first_name.strip()
    if payload.last_name is not None:
        current_user.last_name = payload.last_name.strip()
    if payload.phone is not None:
        current_user.phone = payload.phone.strip()
    if payload.address is not None:
        current_user.address = payload.address.strip()

    db.add(current_user)
    db.commit()
    db.refresh(current_user)
    return serialize_user(current_user, db=db)


@router.post(
    "/change-password",
    response_model=MessageResponse,
    dependencies=[Depends(rate_limit("auth_change_password", max_requests=10, window_seconds=60))],
)
def change_password(
    payload: ChangePasswordRequest,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    is_valid, _ = verify_password(payload.current_password, current_user.hashed_password)
    if not is_valid:
        raise AppException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Current password is incorrect.",
            code="incorrect_password",
        )

    current_user.hashed_password = hash_password(payload.new_password)
    current_user.token_version += 1
    db.add(current_user)
    db.commit()
    return MessageResponse(message="Password changed successfully. Please sign in again.")


# Temporarily disabled until a production sender email is configured.
# @router.post(
#     "/forgot-password",
#     response_model=ForgotPasswordResponse,
#     dependencies=[
#         Depends(rate_limit("auth_forgot_password", max_requests=10, window_seconds=60))
#     ],
# )
# def forgot_password(
#     payload: ForgotPasswordRequest,
#     db: Annotated[Session, Depends(get_db)],
# ) -> ForgotPasswordResponse:
#     identifier = payload.email.lower().strip()
#     user = db.scalar(
#         select(User).where(
#             or_(
#                 func.lower(User.email) == identifier,
#                 func.lower(User.username) == identifier,
#             )
#         )
#     )
#     dev_token: str | None = None
#     if user is not None and user.is_active:
#         otp_code = generate_numeric_otp(5)
#         user.reset_otp_hash = hash_reset_otp(user.id, otp_code)
#         user.reset_otp_expires_at = datetime.now(UTC) + timedelta(
#             minutes=settings.PASSWORD_RESET_EXPIRE_MINUTES
#         )
#         user.reset_otp_attempts = 0
#         db.add(user)
#         db.commit()
#
#         if settings.EMAIL_BACKEND.lower() == "console" or settings.ENVIRONMENT != "production":
#             dev_token = otp_code
#         get_email_backend().send_email(
#             to=user.email,
#             subject="GymGrid Password Reset Code",
#             body=(
#                 f"Hi {user.full_name},\n\n"
#                 f"Your 5-digit GymGrid password reset code is:\n\n"
#                 f"{otp_code}\n\n"
#                 f"This code expires in {settings.PASSWORD_RESET_EXPIRE_MINUTES} minutes. "
#                 "Enter it in the GymGrid app to set a new password.\n\n"
#                 "If you did not request this, you can safely ignore this email."
#             ),
#         )
#     return ForgotPasswordResponse(
#         message=(
#             "If an account matches that email or username, "
#             "a 5-digit reset code has been sent."
#         ),
#         reset_token=dev_token,
#     )
#
#
# @router.post(
#     "/reset-password",
#     response_model=MessageResponse,
#     dependencies=[Depends(rate_limit("auth_reset_password", max_requests=10, window_seconds=60))],
# )
# def reset_password(
#     payload: ResetPasswordRequest,
#     db: Annotated[Session, Depends(get_db)],
# ) -> MessageResponse:
#     code = payload.token.strip()
#     now = datetime.now(UTC)
#     user: User | None = None
#
#     if "." in code and code.count(".") == 2:
#         try:
#             decoded = decode_token(code, expected_type="password_reset")
#             user_id = int(decoded["sub"])
#             token_version = int(decoded["tv"])
#         except (jwt.PyJWTError, KeyError, ValueError) as exc:
#             raise AppException(
#                 status_code=status.HTTP_400_BAD_REQUEST,
#                 detail="Invalid or expired password reset code.",
#                 code="invalid_reset_token",
#             ) from exc
#
#         user = db.get(User, user_id)
#         if user is None or not user.is_active or user.token_version != token_version:
#             raise AppException(
#                 status_code=status.HTTP_400_BAD_REQUEST,
#                 detail="Password reset code has expired or already been used.",
#                 code="invalid_reset_token",
#             )
#     else:
#         if payload.email and payload.email.strip():
#             ident = payload.email.lower().strip()
#             candidate = db.scalar(
#                 select(User).where(
#                     or_(func.lower(User.email) == ident, func.lower(User.username) == ident)
#                 )
#             )
#             if candidate is not None and candidate.is_active and candidate.reset_otp_hash:
#                 exp = candidate.reset_otp_expires_at
#                 if exp is not None and exp.tzinfo is None:
#                     exp = exp.replace(tzinfo=UTC)
#                 if exp is None or exp < now or candidate.reset_otp_attempts >= 5:
#                     candidate.reset_otp_hash = None
#                     candidate.reset_otp_expires_at = None
#                     db.add(candidate)
#                     db.commit()
#                     raise AppException(
#                         status_code=status.HTTP_400_BAD_REQUEST,
#                         detail="Reset code has expired. Please request a new 5-digit code.",
#                         code="invalid_reset_token",
#                     )
#                 if verify_reset_otp(candidate.id, code, candidate.reset_otp_hash):
#                     user = candidate
#                 else:
#                     candidate.reset_otp_attempts += 1
#                     if candidate.reset_otp_attempts >= 5:
#                         candidate.reset_otp_hash = None
#                         candidate.reset_otp_expires_at = None
#                     db.add(candidate)
#                     db.commit()
#         else:
#             candidates = list(
#                 db.scalars(
#                     select(User).where(
#                         User.is_active.is_(True),
#                         User.reset_otp_hash.is_not(None),
#                     )
#                 ).all()
#             )
#             for candidate in candidates:
#                 exp = candidate.reset_otp_expires_at
#                 if exp is not None and exp.tzinfo is None:
#                     exp = exp.replace(tzinfo=UTC)
#                 if exp is not None and exp >= now and candidate.reset_otp_attempts < 5:
#                     if candidate.reset_otp_hash and verify_reset_otp(
#                         candidate.id, code, candidate.reset_otp_hash
#                     ):
#                         user = candidate
#                         break
#
#         if user is None:
#             raise AppException(
#                 status_code=status.HTTP_400_BAD_REQUEST,
#                 detail="Invalid or expired 5-digit reset code.",
#                 code="invalid_reset_token",
#             )
#
#     user.hashed_password = hash_password(payload.new_password)
#     user.token_version += 1
#     user.reset_otp_hash = None
#     user.reset_otp_expires_at = None
#     user.reset_otp_attempts = 0
#     db.add(user)
#     db.commit()
#     return MessageResponse(message="Password has been reset successfully. You may now sign in.")
