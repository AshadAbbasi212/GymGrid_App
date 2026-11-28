from decimal import Decimal
from typing import Annotated

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from app.core.dependencies import (
    assert_gym_access,
    get_current_user,
    require_role,
    resolve_scoped_gym_id,
)
from app.core.errors import AppException
from app.db.session import get_db
from app.models.commerce import StoreOrder, StoreProduct
from app.models.enums import (
    PaymentMethod,
    ProductCategory,
    StoreOrderStatus,
    UserRole,
)
from app.models.membership import Member
from app.models.user import User
from app.schemas.commerce import (
    StoreOrderCreate,
    StoreOrderRead,
    StoreOrderUpdate,
    StoreProductCreate,
    StoreProductRead,
    StoreProductUpdate,
)
from app.schemas.common import MessageResponse, PaginatedResponse
from app.services.audit_service import record_audit_log
from app.services.pagination import paginate_scalars

router = APIRouter(prefix="/store", tags=["Supplements, Drinks & Store"])


def _serialize_product(product: StoreProduct) -> StoreProductRead:
    return StoreProductRead(
        id=product.id,
        gym_id=product.gym_id,
        gym_name=product.gym.name if product.gym else None,
        gym_currency=product.gym.currency if product.gym else "USD",
        name=product.name,
        category=product.category,
        description=product.description,
        price=product.price,
        stock_quantity=product.stock_quantity,
        is_active=product.is_active,
        created_at=product.created_at,
        updated_at=product.updated_at,
    )


def _serialize_order(order: StoreOrder) -> StoreOrderRead:
    member_name = None
    member_email = None
    if order.member and order.member.user:
        member_name = order.member.user.full_name
        member_email = order.member.user.email
    return StoreOrderRead(
        id=order.id,
        gym_id=order.gym_id,
        gym_name=order.gym.name if order.gym else None,
        gym_currency=order.gym.currency if order.gym else "USD",
        member_id=order.member_id,
        member_name=member_name,
        member_email=member_email,
        product_id=order.product_id,
        product_name=order.product_name,
        product_category=order.product_category,
        quantity=order.quantity,
        unit_price=order.unit_price,
        total_amount=order.total_amount,
        payment_method=order.payment_method,
        status=order.status,
        notes=order.notes,
        purchased_at=order.purchased_at,
    )


def _load_product_or_404(db: Session, product_id: int, *, for_update: bool = False) -> StoreProduct:
    stmt = (
        select(StoreProduct)
        .options(selectinload(StoreProduct.gym))
        .where(StoreProduct.id == product_id)
    )
    if for_update:
        stmt = stmt.with_for_update()
    product = db.scalar(stmt)
    if product is None:
        raise AppException(
            status.HTTP_404_NOT_FOUND, "Product not found.", code="product_not_found"
        )
    return product


def _load_order_or_404(db: Session, order_id: int) -> StoreOrder:
    order = db.scalar(
        select(StoreOrder)
        .options(
            selectinload(StoreOrder.gym),
            selectinload(StoreOrder.member).selectinload(Member.user),
        )
        .where(StoreOrder.id == order_id)
    )
    if order is None:
        raise AppException(status.HTTP_404_NOT_FOUND, "Order not found.", code="order_not_found")
    return order


@router.get("/products", response_model=PaginatedResponse[StoreProductRead])
def list_store_products(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    category: ProductCategory | None = Query(default=None),
    active_only: bool | None = Query(default=None),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=24, ge=1, le=100),
) -> PaginatedResponse[StoreProductRead]:
    if current_user.role == UserRole.MEMBER:
        member = db.scalar(select(Member).where(Member.user_id == current_user.id))
        if member is None:
            return PaginatedResponse(
                items=[], total=0, page=page, page_size=page_size, total_pages=1
            )
        scoped_gym_id: int | None = member.gym_id
        effective_active_only: bool | None = True if active_only is None else active_only
    else:
        scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
        effective_active_only = active_only

    stmt = select(StoreProduct).options(selectinload(StoreProduct.gym))
    if scoped_gym_id is not None:
        stmt = stmt.where(StoreProduct.gym_id == scoped_gym_id)
    if category is not None:
        stmt = stmt.where(StoreProduct.category == category)
    if effective_active_only is True:
        stmt = stmt.where(StoreProduct.is_active.is_(True))
    elif effective_active_only is False:
        stmt = stmt.where(StoreProduct.is_active.is_(False))
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                StoreProduct.name.ilike(term),
                StoreProduct.description.ilike(term),
            )
        )

    stmt = stmt.order_by(
        StoreProduct.category.asc(), StoreProduct.name.asc(), StoreProduct.id.desc()
    )
    products, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_product(p) for p in products],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/products", response_model=StoreProductRead, status_code=status.HTTP_201_CREATED)
def create_store_product(
    payload: StoreProductCreate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
) -> StoreProductRead:
    scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
    if scoped_gym_id is None:
        raise AppException(
            status.HTTP_400_BAD_REQUEST,
            "A gym must be specified when adding a store product.",
            code="gym_id_required",
        )

    product = StoreProduct(
        gym_id=scoped_gym_id,
        name=payload.name.strip(),
        category=payload.category,
        description=payload.description.strip() if payload.description else None,
        price=payload.price,
        stock_quantity=payload.stock_quantity,
        is_active=payload.is_active,
    )
    db.add(product)
    db.flush()
    record_audit_log(
        db,
        actor=current_user,
        gym_id=scoped_gym_id,
        entity_type="store_product",
        entity_id=product.id,
        action="create",
        summary=f"Added {product.category.value} '{product.name}' ({product.price:.2f})",
    )
    db.commit()
    return _serialize_product(_load_product_or_404(db, product.id))


@router.patch("/products/{product_id}", response_model=StoreProductRead)
def update_store_product(
    product_id: int,
    payload: StoreProductUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> StoreProductRead:
    product = _load_product_or_404(db, product_id)
    assert_gym_access(current_user, db, product.gym_id)

    changes: dict[str, object] = {}
    if payload.name is not None:
        product.name = payload.name.strip()
        changes["name"] = product.name
    if payload.category is not None:
        product.category = payload.category
        changes["category"] = product.category.value
    if payload.description is not None:
        product.description = payload.description.strip() or None
    if payload.price is not None:
        product.price = payload.price
        changes["price"] = str(product.price)
    if payload.stock_quantity is not None:
        product.stock_quantity = payload.stock_quantity
        changes["stock_quantity"] = product.stock_quantity
    if payload.is_active is not None:
        product.is_active = payload.is_active
        changes["is_active"] = product.is_active

    db.add(product)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=product.gym_id,
        entity_type="store_product",
        entity_id=product.id,
        action="update",
        summary=f"Updated product '{product.name}'",
        changes=changes or None,
    )
    db.commit()
    return _serialize_product(_load_product_or_404(db, product.id))


@router.delete("/products/{product_id}", response_model=MessageResponse)
def delete_store_product(
    product_id: int,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> MessageResponse:
    product = _load_product_or_404(db, product_id)
    assert_gym_access(current_user, db, product.gym_id)
    name = product.name
    gym_id = product.gym_id
    db.delete(product)
    record_audit_log(
        db,
        actor=current_user,
        gym_id=gym_id,
        entity_type="store_product",
        entity_id=product_id,
        action="delete",
        summary=f"Deleted store product '{name}'",
    )
    db.commit()
    return MessageResponse(message="Product deleted.")


@router.get("/orders", response_model=PaginatedResponse[StoreOrderRead])
def list_store_orders(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    gym_id: int | None = Query(default=None),
    member_id: int | None = Query(default=None),
    category: ProductCategory | None = Query(default=None),
    order_status: StoreOrderStatus | None = Query(default=None, alias="status"),
    search: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
) -> PaginatedResponse[StoreOrderRead]:
    stmt = (
        select(StoreOrder)
        .outerjoin(StoreOrder.member)
        .outerjoin(Member.user)
        .options(
            selectinload(StoreOrder.gym),
            selectinload(StoreOrder.member).selectinload(Member.user),
        )
    )

    if current_user.role == UserRole.MEMBER:
        member = db.scalar(select(Member).where(Member.user_id == current_user.id))
        if member is None:
            return PaginatedResponse(
                items=[], total=0, page=page, page_size=page_size, total_pages=1
            )
        stmt = stmt.where(StoreOrder.member_id == member.id)
    else:
        scoped_gym_id = resolve_scoped_gym_id(current_user, db, requested_gym_id=gym_id)
        if scoped_gym_id is not None:
            stmt = stmt.where(StoreOrder.gym_id == scoped_gym_id)
        if member_id is not None:
            stmt = stmt.where(StoreOrder.member_id == member_id)

    if category is not None:
        stmt = stmt.where(StoreOrder.product_category == category)
    if order_status is not None:
        stmt = stmt.where(StoreOrder.status == order_status)
    if search and search.strip():
        term = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                StoreOrder.product_name.ilike(term),
                StoreOrder.notes.ilike(term),
                User.first_name.ilike(term),
                User.last_name.ilike(term),
                User.email.ilike(term),
            )
        )

    stmt = stmt.order_by(StoreOrder.purchased_at.desc(), StoreOrder.id.desc())
    orders, total, total_pages = paginate_scalars(db, stmt, page=page, page_size=page_size)
    return PaginatedResponse(
        items=[_serialize_order(o) for o in orders],
        total=total,
        page=page,
        page_size=page_size,
        total_pages=total_pages,
    )


@router.post("/orders", response_model=StoreOrderRead, status_code=status.HTTP_201_CREATED)
def create_store_order(
    payload: StoreOrderCreate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
) -> StoreOrderRead:
    product = _load_product_or_404(db, payload.product_id, for_update=True)

    target_member: Member | None = None
    if current_user.role == UserRole.MEMBER:
        target_member = db.scalar(
            select(Member)
            .options(selectinload(Member.user))
            .where(Member.user_id == current_user.id)
        )
        if target_member is None:
            raise AppException(
                status.HTTP_404_NOT_FOUND,
                "Please select a gym membership before buying items.",
                code="member_not_onboarded",
            )
        if target_member.gym_id != product.gym_id:
            raise AppException(
                status.HTTP_403_FORBIDDEN,
                "You can only purchase items from your own gym.",
                code="cross_gym_forbidden",
            )
        if product.gym and not product.gym.is_active:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "Store is unavailable because this gym is inactive.",
                code="gym_inactive",
            )
        if not product.is_active:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "This item is currently unavailable.",
                code="product_unavailable",
            )
        # Card purchases mark paid right away; cash/bank await front-desk settlement
        order_status = (
            StoreOrderStatus.PAID
            if payload.payment_method == PaymentMethod.CARD
            else StoreOrderStatus.PENDING
        )
    else:
        assert_gym_access(current_user, db, product.gym_id)
        if payload.member_id is not None:
            target_member = db.scalar(
                select(Member)
                .options(selectinload(Member.user))
                .where(Member.id == payload.member_id)
            )
            if target_member is None or target_member.gym_id != product.gym_id:
                raise AppException(
                    status.HTTP_404_NOT_FOUND,
                    "Selected member does not belong to this gym.",
                    code="member_not_found",
                )
        order_status = payload.status or StoreOrderStatus.PAID
        if order_status == StoreOrderStatus.CANCELLED:
            raise AppException(
                status.HTTP_400_BAD_REQUEST,
                "New orders cannot start in cancelled state.",
                code="invalid_order_status",
            )

    if product.stock_quantity < payload.quantity:
        raise AppException(
            status.HTTP_409_CONFLICT,
            f"Only {product.stock_quantity} unit(s) of '{product.name}' remain in stock.",
            code="insufficient_stock",
        )

    product.stock_quantity -= payload.quantity
    total_amount = (Decimal(product.price) * payload.quantity).quantize(Decimal("0.01"))

    order = StoreOrder(
        gym_id=product.gym_id,
        member_id=target_member.id if target_member else None,
        product_id=product.id,
        product_name=product.name,
        product_category=product.category,
        quantity=payload.quantity,
        unit_price=product.price,
        total_amount=total_amount,
        payment_method=payload.payment_method,
        status=order_status,
        notes=payload.notes.strip() if payload.notes else None,
    )
    db.add(product)
    db.add(order)
    db.flush()

    buyer_label = (
        target_member.user.full_name
        if target_member and target_member.user
        else "Walk-in Customer"
    )
    record_audit_log(
        db,
        actor=current_user,
        gym_id=product.gym_id,
        entity_type="store_order",
        entity_id=order.id,
        action="create",
        summary=(
            f"Store sale #{order.id}: {order.quantity}x {order.product_name} "
            f"({order.total_amount:.2f}, {order.status.value}) — {buyer_label}"
        ),
        changes={
            "product_id": product.id,
            "quantity": order.quantity,
            "total_amount": str(order.total_amount),
            "status": order.status.value,
        },
    )
    db.commit()
    return _serialize_order(_load_order_or_404(db, order.id))


@router.patch("/orders/{order_id}", response_model=StoreOrderRead)
def update_store_order(
    order_id: int,
    payload: StoreOrderUpdate,
    current_user: Annotated[User, Depends(require_role(UserRole.SUPER_ADMIN, UserRole.GYM_ADMIN))],
    db: Annotated[Session, Depends(get_db)],
) -> StoreOrderRead:
    order = _load_order_or_404(db, order_id)
    assert_gym_access(current_user, db, order.gym_id)

    prev_status = order.status
    next_status = payload.status
    if order.product_id is not None and prev_status != next_status:
        product = db.scalar(
            select(StoreProduct).where(StoreProduct.id == order.product_id).with_for_update()
        )
        if product is not None:
            if (
                prev_status != StoreOrderStatus.CANCELLED
                and next_status == StoreOrderStatus.CANCELLED
            ):
                product.stock_quantity += order.quantity
                db.add(product)
            elif (
                prev_status == StoreOrderStatus.CANCELLED
                and next_status != StoreOrderStatus.CANCELLED
            ):
                if product.stock_quantity < order.quantity:
                    raise AppException(
                        status.HTTP_409_CONFLICT,
                        f"Insufficient stock to reactivate ({product.stock_quantity} available).",
                        code="insufficient_stock",
                    )
                product.stock_quantity -= order.quantity
                db.add(product)

    order.status = next_status
    if payload.notes is not None:
        order.notes = payload.notes.strip() or None
    db.add(order)

    record_audit_log(
        db,
        actor=current_user,
        gym_id=order.gym_id,
        entity_type="store_order",
        entity_id=order.id,
        action="update",
        summary=f"Updated store order #{order.id} ({prev_status.value} -> {next_status.value})",
    )
    db.commit()
    return _serialize_order(_load_order_or_404(db, order.id))
