from datetime import UTC, datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.models.enums import PaymentStatus, ReminderType
from app.models.membership import Member
from app.models.operations import ReminderLog
from app.schemas.operations import ReminderRunSummary
from app.services.email_service import EmailBackend, get_email_backend
from app.services.serializers import compute_expiry_info, format_money, today_utc


def run_due_and_renewal_reminders(
    db: Session,
    *,
    gym_id: int | None = None,
    email_backend: EmailBackend | None = None,
) -> ReminderRunSummary:
    backend = email_backend or get_email_backend()
    today = today_utc()
    soon_cutoff = today + timedelta(days=7)
    recent_cutoff = datetime.now(UTC) - timedelta(hours=24)

    stmt = (
        select(Member)
        .options(
            selectinload(Member.user),
            selectinload(Member.gym),
            selectinload(Member.membership_plan),
            selectinload(Member.payments),
        )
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

        reminder_type: ReminderType | None = None
        subject = ""
        body = ""

        if is_expired or (has_unpaid and end_date is not None and end_date <= today):
            overdue_flagged += 1
            reminder_type = ReminderType.OVERDUE_FEE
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
        elif end_date is not None and today <= end_date <= soon_cutoff:
            expiring_flagged += 1
            reminder_type = ReminderType.EXPIRING_SOON
            subject = f"[{member.gym.name}] Membership Renewal Reminder"
            plan_label = member.membership_plan.name if member.membership_plan else "Gym Plan"
            body = (
                f"Hi {member.user.full_name},\n\n"
                f"Your membership plan ({plan_label}) "
                f"at {member.gym.name} expires on {end_date.isoformat()}.\n"
                f"Renew soon to avoid any interruption in access.\n"
            )

        if reminder_type is None:
            continue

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

        backend.send_email(to=member.user.email, subject=subject, body=body)
        db.add(
            ReminderLog(
                member_id=member.id,
                gym_id=member.gym_id,
                reminder_type=reminder_type,
                recipient_email=member.user.email,
                subject=subject,
                message=body,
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
