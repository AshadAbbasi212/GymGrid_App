import logging
import smtplib
from dataclasses import dataclass
from email.message import EmailMessage
from typing import Protocol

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


def get_email_backend() -> EmailBackend:
    if settings.EMAIL_BACKEND.lower() == "smtp":
        return SmtpEmailBackend()
    return ConsoleEmailBackend()
