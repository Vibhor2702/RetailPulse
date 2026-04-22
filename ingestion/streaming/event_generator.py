"""
RetailPulse — Synthetic Clickstream Event Generator

Generates realistic e-commerce clickstream events using Faker and sends them
to Snowflake via the Snowpipe Streaming client. Simulates a realistic user
journey funnel: page_view → add_to_cart → checkout → purchase.

Usage:
    python ingestion/streaming/event_generator.py
    python ingestion/streaming/event_generator.py --rps 5 --duration 300

Arguments:
    --rps       Events per second to generate (default: 2)
    --duration  How long to run in seconds (default: 600 = 10 min). 0 = forever.
    --dry-run   Generate events but don't send to Snowflake (for testing)
"""

from __future__ import annotations

import argparse
import logging
import random
import time
import uuid
from datetime import datetime, timezone
from typing import Optional

from faker import Faker

from event_schemas import (
    PageViewEvent,
    AddToCartEvent,
    RemoveFromCartEvent,
    CheckoutEvent,
    PurchaseEvent,
)
from snowpipe_streaming_client import StreamingClient

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
log = logging.getLogger(__name__)

fake = Faker("pt_BR")  # Brazilian locale for realistic city/state data

# ---------------------------------------------------------------------------
# Synthetic product and customer pools (drawn from Olist value ranges)
# ---------------------------------------------------------------------------

PRODUCT_IDS = [str(uuid.uuid4()) for _ in range(500)]
CUSTOMER_IDS = [str(uuid.uuid4()) for _ in range(2000)]

CATEGORIES = [
    "cama_mesa_banho", "beleza_saude", "esporte_lazer", "informatica_acessorios",
    "moveis_decoracao", "utilidades_domesticas", "relogios_presentes", "telefonia",
    "ferramentas_jardim", "automotivo", "brinquedos", "livros_interesse_geral",
]

UTM_SOURCES  = ["google", "facebook", "instagram", "email", "organic", None]
UTM_MEDIUMS  = ["cpc", "social", "email", "organic", None]
UTM_CAMPAIGNS = ["summer_sale_2024", "black_friday", "retargeting", "brand", None]
DEVICES = ["mobile", "desktop", "tablet"]
DEVICE_WEIGHTS = [0.55, 0.35, 0.10]  # mobile-first Brazilian market


def new_session() -> dict:
    """Create a fresh session context."""
    customer_id = random.choice(CUSTOMER_IDS) if random.random() > 0.3 else None
    utm_idx = random.randint(0, len(UTM_SOURCES) - 1)
    return {
        "session_id": str(uuid.uuid4()),
        "customer_id": customer_id,
        "device_type": random.choices(DEVICES, weights=DEVICE_WEIGHTS)[0],
        "utm_source": UTM_SOURCES[utm_idx],
        "utm_medium": UTM_MEDIUMS[utm_idx],
        "utm_campaign": UTM_CAMPAIGNS[utm_idx],
    }


def generate_session_events(session: dict) -> list[dict]:
    """
    Generate a realistic funnel for one user session.
    Funnel conversion rates modelled on typical e-commerce benchmarks:
      - 100% of sessions have at least one page view
      - 30% add to cart
      - 15% reach checkout
      - 8% complete purchase
    """
    events = []
    base = {
        "session_id":   session["session_id"],
        "customer_id":  session["customer_id"],
        "device_type":  session["device_type"],
        "utm_source":   session["utm_source"],
        "utm_medium":   session["utm_medium"],
        "utm_campaign": session["utm_campaign"],
    }

    # 1. Page view (homepage or category page)
    events.append(PageViewEvent(
        **base,
        page_url=f"https://retailpulse.com/{'category/' + random.choice(CATEGORIES) if random.random() > 0.4 else ''}",
        page_section="homepage" if random.random() > 0.5 else "category",
    ).to_snowpipe_row())

    # 2. Product page view
    product_id = random.choice(PRODUCT_IDS)
    events.append(PageViewEvent(
        **base,
        product_id=product_id,
        page_url=f"https://retailpulse.com/product/{product_id}",
        page_section="product",
    ).to_snowpipe_row())

    # 3. Add to cart (30% of sessions)
    if random.random() < 0.30:
        unit_price = round(random.uniform(15.0, 800.0), 2)
        events.append(AddToCartEvent(
            **base,
            product_id=product_id,
            quantity=random.choice([1, 1, 1, 2]),
            unit_price=unit_price,
            page_url=f"https://retailpulse.com/product/{product_id}",
        ).to_snowpipe_row())

        # Occasionally remove and re-add (browsing behavior)
        if random.random() < 0.10:
            events.append(RemoveFromCartEvent(
                **base,
                product_id=product_id,
                page_url="https://retailpulse.com/cart",
            ).to_snowpipe_row())

        # 4. Checkout (50% of add-to-cart sessions)
        if random.random() < 0.50:
            cart_value = round(unit_price * random.choice([1, 1, 2]), 2)
            events.append(CheckoutEvent(
                **base,
                cart_value=cart_value,
                item_count=random.randint(1, 3),
                page_url="https://retailpulse.com/checkout",
            ).to_snowpipe_row())

            # 5. Purchase (55% of checkout sessions)
            if random.random() < 0.55:
                order_id = str(uuid.uuid4())
                events.append(PurchaseEvent(
                    **base,
                    product_id=product_id,
                    order_id=order_id,
                    order_value=cart_value,
                    payment_type=random.choice(["credit_card", "credit_card", "boleto", "voucher"]),
                    page_url="https://retailpulse.com/order/confirmation",
                ).to_snowpipe_row())

    return events


def run(
    rps: float = 2.0,
    duration_secs: int = 600,
    dry_run: bool = False,
) -> None:
    client: Optional[StreamingClient] = None
    if not dry_run:
        from snowpipe_streaming_client import StreamingClient
        client = StreamingClient()
        client.open()

    interval = 1.0 / rps
    start = time.time()
    total_events = 0
    total_sessions = 0

    log.info(
        f"Starting event generator | rps={rps} | "
        f"duration={'∞' if duration_secs == 0 else f'{duration_secs}s'} | "
        f"dry_run={dry_run}"
    )

    try:
        while True:
            if duration_secs > 0 and (time.time() - start) >= duration_secs:
                break

            session = new_session()
            events = generate_session_events(session)
            total_sessions += 1
            total_events += len(events)

            if dry_run:
                log.debug(f"Session {session['session_id'][:8]} → {len(events)} events")
            else:
                client.insert_rows(events)

            if total_sessions % 50 == 0:
                elapsed = time.time() - start
                log.info(
                    f"Progress: {total_sessions} sessions | "
                    f"{total_events} events | "
                    f"{total_events / elapsed:.1f} events/s"
                )

            time.sleep(interval)

    except KeyboardInterrupt:
        log.info("Interrupted by user.")
    finally:
        if client:
            client.close()
        elapsed = time.time() - start
        log.info(
            f"Done | {total_sessions} sessions | {total_events} events | "
            f"{elapsed:.0f}s elapsed"
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="RetailPulse clickstream event generator")
    parser.add_argument("--rps",      type=float, default=2.0,  help="Events per second")
    parser.add_argument("--duration", type=int,   default=600,  help="Run duration in seconds (0=forever)")
    parser.add_argument("--dry-run",  action="store_true",       help="Generate but don't send to Snowflake")
    args = parser.parse_args()

    run(rps=args.rps, duration_secs=args.duration, dry_run=args.dry_run)
