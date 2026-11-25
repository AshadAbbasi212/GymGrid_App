import json
from typing import Any

from sqlalchemy.orm import Session

from app.models.operations import AuditLog
from app.models.user import User


def record_audit_log(
    db: Session,
    *,
    actor: User | None,
    gym_id: int | None,
    entity_type: str,
    entity_id: int,
    action: str,
    summary: str,
    changes: dict[str, Any] | None = None,
) -> AuditLog:
    entry = AuditLog(
        actor_user_id=actor.id if actor else None,
        actor_username=actor.username if actor else "system",
        gym_id=gym_id,
        entity_type=entity_type,
        entity_id=entity_id,
        action=action,
        summary=summary[:500],
        changes_json=json.dumps(changes, default=str) if changes else None,
    )
    db.add(entry)
    return entry
