import logging
from datetime import UTC, date, datetime, timedelta

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session, selectinload

from app.models.enums import PaymentStatus, ReminderType
from app.models.membership import Member
from app.models.operations import ReminderLog
from app.models.payment import Payment
from app.schemas.operations import (
    InAppNotificationRead,
    InAppNotificationsResponse,
    ReminderRunSummary,
)
from app.services.email_service import EmailBackend
from app.services.serializers import compute_expiry_info, format_money, today_utc

# from app.services.email_service import get_email_backend

logger = logging.getLogger("gymgrid.reminders")


def evaluate_member_reminder(
    member: Member,
    reference_date: date | None = None,
) -> tuple[ReminderType, str, str] | None:
    """Return (reminder_type, subject, body) if member needs a due/renewal notice."""
    today = reference_date or today_utc()
    soon_cutoff = today + timedelta(days=7)
    end_date, is_expired, _ = compute_expiry_info(member, reference_date=today)

    latest_payment = (
        max(member.payments, key=lambda p: (p.payment_date, p.id))
        if member.payments
        else None
    )
    has_unpaid = (
        latest_payment is not None
        and latest_payment.status in (PaymentStatus.PENDING, PaymentStatus.FAILED)
    )

    if is_expired or (has_unpaid and end_date is not None and end_date <= today):
        due_str = end_date.isoformat() if end_date else "immediately"
        amount_str = (
            format_money(member.membership_plan.price, member.gym.currency)
            if member.membership_plan
            else "your membership fee"
        )
        subject = f"[{member.gym.name}] Membership Fee Overdue Notice"
        body = (
            f"Hi {member.user.full_name},\n\n"
            f"Your membership at {member.gym.name} was due on {due_str}. "
            f"Please settle {amount_str} to keep your membership active.\n"
        )
        return (ReminderType.OVERDUE_FEE, subject, body)

    if end_date is not None and today <= end_date <= soon_cutoff:
        subject = f"[{member.gym.name}] Membership Renewal Reminder"
        plan_label = member.membership_plan.name if member.membership_plan else "Gym Plan"
        body = (
            f"Hi {member.user.full_name},\n\n"
            f"Your membership plan ({plan_label}) "
            f"at {member.gym.name} expires on {end_date.isoformat()}.\n"
            f"Renew soon to avoid any interruption in access.\n"
        )
        return (ReminderType.EXPIRING_SOON, subject, body)

    return None


def get_member_checkin_warnings(
    db: Session,
    member: Member,
    reference_date: date | None = None,
) -> list[str]:
    """Return human-readable reception alerts for expiring plans or unpaid balances."""
    today = reference_date or today_utc()
    end_date, is_expired, days_remaining = compute_expiry_info(member, reference_date=today)
    warnings: list[str] = []

    if is_expired and end_date is not None:
        warnings.append(f"Membership expired on {end_date.isoformat()}.")
    elif end_date is not None and days_remaining is not None and 0 <= days_remaining <= 7:
        if days_remaining == 0:
            warnings.append("Membership expires today.")
        else:
            warnings.append(
                f"Membership expires in {days_remaining} day(s) ({end_date.isoformat()})."
            )

    latest_payment = db.scalar(
        select(Payment)
        .where(Payment.member_id == member.id)
        .order_by(Payment.payment_date.desc(), Payment.id.desc())
        .limit(1)
    )
    if latest_payment is not None and latest_payment.status in (
        PaymentStatus.PENDING,
        PaymentStatus.FAILED,
    ):
        amount_str = format_money(latest_payment.amount, member.gym.currency)
        warnings.append(
            f"Unpaid balance of {amount_str} (status: {latest_payment.status.value})."
        )

    return warnings


def ensure_reminder_logged_if_needed(
    db: Session,
    member: Member,
    *,
    reference_date: date | None = None,
) -> ReminderLog | None:
    """Create a ReminderLog if the member qualifies and was not notified in the last 24h."""
    evaluated = evaluate_member_reminder(member, reference_date=reference_date)
    if evaluated is None or not member.user or not member.user.email:
        return None

    reminder_type, subject, body = evaluated
    recent_cutoff = datetime.now(UTC) - timedelta(hours=24)
    already_sent = db.scalar(
        select(ReminderLog.id).where(
            ReminderLog.member_id == member.id,
            ReminderLog.reminder_type == reminder_type,
            ReminderLog.sent_at >= recent_cutoff,
        )
    )
    if already_sent is not None:
        return None

    log = ReminderLog(
        member_id=member.id,
        gym_id=member.gym_id,
        reminder_type=reminder_type,
        recipient_email=member.user.email,
        subject=subject,
        message=body,
        is_read_by_member=False,
        is_read_by_admin=False,
    )
    db.add(log)
    return log


def run_due_and_renewal_reminders(
    db: Session,
    *,
    gym_id: int | None = None,
    email_backend: EmailBackend | None = None,
) -> ReminderRunSummary:
    # Outbound reminder email dispatch is commented out;
    # reminders still log in-app for Member & Admin.
    # backend = email_backend or get_email_backend()
    _ = email_backend
    today = today_utc()
    recent_cutoff = datetime.now(UTC) - timedelta(hours=24)

    stmt = select(Member).options(
        selectinload(Member.user),
        selectinload(Member.gym),
        selectinload(Member.membership_plan),
        selectinload(Member.payments),
    )
    if gym_id is not None:
        stmt = stmt.where(Member.gym_id == gym_id)

    members = list(db.scalars(stmt).all())
    expiring_flagged = 0
    overdue_flagged = 0
    emails_sent = 0
    skipped_recent = 0

    for member in members:
        if not member.user or not member.user.email:
            continue

        evaluated = evaluate_member_reminder(member, reference_date=today)
        if evaluated is None:
            continue

        reminder_type, subject, body = evaluated
        if reminder_type == ReminderType.OVERDUE_FEE:
            overdue_flagged += 1
        else:
            expiring_flagged += 1

        already_sent = db.scalar(
            select(ReminderLog.id).where(
                ReminderLog.member_id == member.id,
                ReminderLog.reminder_type == reminder_type,
                ReminderLog.sent_at >= recent_cutoff,
            )
        )
        if already_sent is not None:
            skipped_recent += 1
            continue

        # Uncomment below (and `backend = ...` above) when you want to send reminder emails too:
        # try:
        #     backend.send_email(to=member.user.email, subject=subject, body=body)
        # except Exception as exc:
        #     logger.warning("Failed to send reminder email to %s: %s", member.user.email, exc)
        db.add(
            ReminderLog(
                member_id=member.id,
                gym_id=member.gym_id,
                reminder_type=reminder_type,
                recipient_email=member.user.email,
                subject=subject,
                message=body,
                is_read_by_member=False,
                is_read_by_admin=False,
            )
        )
        emails_sent += 1

    db.commit()
    return ReminderRunSummary(
        expiring_flagged=expiring_flagged,
        overdue_flagged=overdue_flagged,
        emails_sent=emails_sent,
        skipped_recent=skipped_recent,
    )


def list_in_app_notifications(
    db: Session,
    *,
    audience: str,
    member_id: int | None = None,
    gym_id: int | None = None,
    limit: int = 20,
) -> InAppNotificationsResponse:
    """Fetch in-app reminder notifications for either a member or gym/super admin."""
    is_member_view = audience == "member"
    read_col = ReminderLog.is_read_by_member if is_member_view else ReminderLog.is_read_by_admin

    stmt = (
        select(ReminderLog)
        .options(
            selectinload(ReminderLog.member).selectinload(Member.user),
            selectinload(ReminderLog.gym),
        )
        .order_by(ReminderLog.sent_at.desc(), ReminderLog.id.desc())
        .limit(limit)
    )
    unread_stmt = select(func.count(ReminderLog.id)).where(read_col.is_(False))

    if member_id is not None:
        stmt = stmt.where(ReminderLog.member_id == member_id)
        unread_stmt = unread_stmt.where(ReminderLog.member_id == member_id)
    if gym_id is not None:
        stmt = stmt.where(ReminderLog.gym_id == gym_id)
        unread_stmt = unread_stmt.where(ReminderLog.gym_id == gym_id)

    logs = list(db.scalars(stmt).all())
    unread_count = int(db.scalar(unread_stmt) or 0)

    items: list[InAppNotificationRead] = []
    for log in logs:
        member_name = log.member.user.full_name if log.member and log.member.user else "Member"
        gym_name = log.gym.name if log.gym else f"Gym #{log.gym_id}"
        title = (
            "Overdue Fee Notice"
            if log.reminder_type == ReminderType.OVERDUE_FEE
            else "Membership Expiring Soon"
        )
        if not is_member_view:
            title = f"{member_name} — {title}"
        items.append(
            InAppNotificationRead(
                id=log.id,
                reminder_type=log.reminder_type,
                member_id=log.member_id,
                member_name=member_name,
                gym_id=log.gym_id,
                gym_name=gym_name,
                title=title,
                message=log.message.strip(),
                is_read=log.is_read_by_member if is_member_view else log.is_read_by_admin,
                sent_at=log.sent_at,
                action_href=(
                    "/member/change-plan" if is_member_view else f"/gym/members/{log.member_id}"
                ),
            )
        )
    return InAppNotificationsResponse(unread_count=unread_count, items=items)


def mark_in_app_notifications_read(
    db: Session,
    *,
    audience: str,
    notification_id: int | None = None,
    member_id: int | None = None,
    gym_id: int | None = None,
) -> int:
    """Mark one or all in-app notifications as read for the given audience."""
    is_member_view = audience == "member"
    values = {"is_read_by_member": True} if is_member_view else {"is_read_by_admin": True}
    stmt = update(ReminderLog).values(**values)
    if notification_id is not None:
        stmt = stmt.where(ReminderLog.id == notification_id)
    if member_id is not None:
        stmt = stmt.where(ReminderLog.member_id == member_id)
    if gym_id is not None:
        stmt = stmt.where(ReminderLog.gym_id == gym_id)
    result = db.execute(stmt)
    db.commit()
    return int(getattr(result, "rowcount", 0) or 0)
