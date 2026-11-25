import math
from typing import Any

from sqlalchemy import Select, func, select
from sqlalchemy.orm import Session


def paginate_scalars(
    db: Session,
    stmt: Select[Any],
    page: int = 1,
    page_size: int = 20,
) -> tuple[list[Any], int, int]:
    safe_page = max(1, page)
    safe_page_size = max(1, min(page_size, 100))

    count_stmt = select(func.count()).select_from(stmt.order_by(None).subquery())
    total = int(db.scalar(count_stmt) or 0)
    total_pages = max(1, math.ceil(total / safe_page_size)) if total > 0 else 1

    offset = (safe_page - 1) * safe_page_size
    items = list(db.scalars(stmt.offset(offset).limit(safe_page_size)).all())
    return items, total, total_pages
