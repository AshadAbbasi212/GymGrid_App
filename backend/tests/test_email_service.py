from unittest.mock import MagicMock

import pytest

from app.core.config import settings
from app.services.email_service import (
    BrevoApiEmailBackend,
    ConsoleEmailBackend,
    SmtpEmailBackend,
    get_email_backend,
)


def test_get_email_backend_selection(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(settings, "EMAIL_BACKEND", "console")
    assert isinstance(get_email_backend(), ConsoleEmailBackend)

    monkeypatch.setattr(settings, "EMAIL_BACKEND", "smtp")
    assert isinstance(get_email_backend(), SmtpEmailBackend)

    monkeypatch.setattr(settings, "EMAIL_BACKEND", "brevo")
    assert isinstance(get_email_backend(), BrevoApiEmailBackend)


def test_brevo_api_email_backend_sends_expected_payload(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(settings, "BREVO_API_KEY", "test-brevo-key")
    monkeypatch.setattr(settings, "EMAIL_FROM", "noreply@gymgrid.fit")
    monkeypatch.setattr(settings, "APP_NAME", "GymGrid API")

    mock_response = MagicMock()
    mock_post = MagicMock(return_value=mock_response)
    monkeypatch.setattr("app.services.email_service.httpx.post", mock_post)

    BrevoApiEmailBackend().send_email(
        to="member@example.com",
        subject="GymGrid Password Reset Request",
        body="Your token: abc123",
    )

    mock_post.assert_called_once()
    args, kwargs = mock_post.call_args
    assert args[0] == "https://api.brevo.com/v3/smtp/email"
    assert kwargs["headers"]["api-key"] == "test-brevo-key"
    assert kwargs["json"] == {
        "sender": {"email": "noreply@gymgrid.fit", "name": "GymGrid API"},
        "to": [{"email": "member@example.com"}],
        "subject": "GymGrid Password Reset Request",
        "textContent": "Your token: abc123",
    }
    mock_response.raise_for_status.assert_called_once()


def test_brevo_api_email_backend_requires_key(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(settings, "BREVO_API_KEY", "")
    with pytest.raises(ValueError, match="BREVO_API_KEY"):
        BrevoApiEmailBackend().send_email(
            to="member@example.com",
            subject="Test",
            body="Hello",
        )
