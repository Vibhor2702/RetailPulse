"""
RetailPulse — Clickstream Event Schemas

Pydantic models for all clickstream event types.
Validation ensures events conform to schema before being sent to Snowpipe Streaming.
The raw_payload field carries the full event dict for schema evolution flexibility.
"""

from __future__ import annotations

import json
import uuid
from datetime import datetime, timezone
from typing import Literal, Optional
from pydantic import BaseModel, Field, field_validator


class BaseEvent(BaseModel):
    """Common fields shared across all event types."""

    event_id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    session_id: str
    customer_id: Optional[str] = None  # null for anonymous sessions
    event_type: str
    product_id: Optional[str] = None
    event_timestamp: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc)
    )
    page_url: Optional[str] = None
    device_type: Literal["mobile", "desktop", "tablet"] = "desktop"
    referrer_url: Optional[str] = None
    utm_source: Optional[str] = None
    utm_medium: Optional[str] = None
    utm_campaign: Optional[str] = None

    @field_validator("event_timestamp", mode="before")
    @classmethod
    def ensure_utc(cls, v: datetime) -> datetime:
        if isinstance(v, datetime) and v.tzinfo is None:
            return v.replace(tzinfo=timezone.utc)
        return v

    def to_snowpipe_row(self) -> dict:
        """Serialize event to a flat dict for Snowpipe Streaming row insertion."""
        data = self.model_dump()
        return {
            "EVENT_ID":        data["event_id"],
            "SESSION_ID":      data["session_id"],
            "CUSTOMER_ID":     data.get("customer_id"),
            "EVENT_TYPE":      data["event_type"],
            "PRODUCT_ID":      data.get("product_id"),
            "EVENT_TIMESTAMP": data["event_timestamp"].isoformat(),
            "PAGE_URL":        data.get("page_url"),
            "DEVICE_TYPE":     data.get("device_type"),
            "REFERRER_URL":    data.get("referrer_url"),
            "UTM_SOURCE":      data.get("utm_source"),
            "UTM_MEDIUM":      data.get("utm_medium"),
            "UTM_CAMPAIGN":    data.get("utm_campaign"),
            "RAW_PAYLOAD":     json.dumps(data),
        }


class PageViewEvent(BaseEvent):
    event_type: Literal["page_view"] = "page_view"
    page_section: Optional[str] = None  # homepage | category | product | cart | checkout


class AddToCartEvent(BaseEvent):
    event_type: Literal["add_to_cart"] = "add_to_cart"
    product_id: str  # required for cart events
    quantity: int = 1
    unit_price: Optional[float] = None


class RemoveFromCartEvent(BaseEvent):
    event_type: Literal["remove_from_cart"] = "remove_from_cart"
    product_id: str
    quantity: int = 1


class CheckoutEvent(BaseEvent):
    event_type: Literal["checkout"] = "checkout"
    cart_value: Optional[float] = None
    item_count: Optional[int] = None


class PurchaseEvent(BaseEvent):
    event_type: Literal["purchase"] = "purchase"
    order_id: str
    order_value: float
    payment_type: Literal["credit_card", "boleto", "voucher", "debit_card"] = "credit_card"
    items: list[dict] = Field(default_factory=list)


# Registry for event type → class mapping
EVENT_TYPES: dict[str, type[BaseEvent]] = {
    "page_view":        PageViewEvent,
    "add_to_cart":      AddToCartEvent,
    "remove_from_cart": RemoveFromCartEvent,
    "checkout":         CheckoutEvent,
    "purchase":         PurchaseEvent,
}
