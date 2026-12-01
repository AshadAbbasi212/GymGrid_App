import logging
import smtplib
from dataclasses import dataclass
from email.message import EmailMessage
from typing import Protocol

import httpx

from app.core.config import settings

logger = logging.getLogger("gymgrid.email")


class EmailBackend(Protocol):
    def send_email(self, *, to: str, subject: str, body: str) -> None: ...


@dataclass
class SentEmailRecord:
    to: str
    subject: str
    body: str


class ConsoleEmailBackend:
    def __init__(self) -> None:
        self.outbox: list[SentEmailRecord] = []

    def send_email(self, *, to: str, subject: str, body: str) -> None:
        self.outbox.append(SentEmailRecord(to=to, subject=subject, body=body))
        logger.info("[EMAIL -> %s] %s\n%s", to, subject, body)


class SmtpEmailBackend:
    def send_email(self, *, to: str, subject: str, body: str) -> None:
        if "\r" in to or "\n" in to or "\r" in subject or "\n" in subject:
            raise ValueError("Email headers cannot contain newline characters.")
        msg = EmailMessage()
        msg["From"] = settings.EMAIL_FROM
        msg["To"] = to.strip()
        msg["Subject"] = subject.strip()
        msg.set_content(body)

        with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=15) as server:
            if settings.SMTP_USE_TLS:
                server.starttls()
            if settings.SMTP_USER and settings.SMTP_PASSWORD:
                server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
            server.send_message(msg)


class BrevoApiEmailBackend:
    """Sends transactional emails via Brevo REST API v3 over HTTPS (port 443)."""

    def send_email(self, *, to: str, subject: str, body: str) -> None:
        if "\r" in to or "\n" in to or "\r" in subject or "\n" in subject:
            raise ValueError("Email headers cannot contain newline characters.")
        if not settings.BREVO_API_KEY:
            raise ValueError("BREVO_API_KEY must be configured when EMAIL_BACKEND=brevo.")
        payload = {
            "sender": {"email": settings.EMAIL_FROM.strip(), "name": settings.APP_NAME},
            "to": [{"email": to.strip()}],
            "subject": subject.strip(),
            "textContent": body,
        }
        response = httpx.post(
            "https://api.brevo.com/v3/smtp/email",
            headers={
                "accept": "application/json",
                "api-key": settings.BREVO_API_KEY.strip(),
                "content-type": "application/json",
            },
            json=payload,
            timeout=15.0,
        )
        response.raise_for_status()


def get_email_backend() -> EmailBackend:
    backend = settings.EMAIL_BACKEND.lower().strip()
    if backend in {"brevo", "brevo_api"}:
        return BrevoApiEmailBackend()
    if backend == "smtp":
        return SmtpEmailBackend()
    return ConsoleEmailBackend()
