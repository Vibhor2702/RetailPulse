"""
RetailPulse — Batch Ingestion Configuration
All credentials are loaded from environment variables. Never hardcode secrets.
"""

import os
from pathlib import Path
from dotenv import load_dotenv

# Load .env file for local development (no-op in CI where secrets are env vars)
load_dotenv(Path(__file__).parent.parent.parent / ".env")


def _require(key: str) -> str:
    value = os.getenv(key)
    if not value:
        raise EnvironmentError(
            f"Required environment variable '{key}' is not set. "
            f"Copy .env.example to .env and fill in your credentials."
        )
    return value


# ---------------------------------------------------------------------------
# Snowflake connection parameters
# ---------------------------------------------------------------------------

SNOWFLAKE_ACCOUNT   = _require("SNOWFLAKE_ACCOUNT")
SNOWFLAKE_USER      = _require("SNOWFLAKE_USER")
SNOWFLAKE_PASSWORD  = os.getenv("SNOWFLAKE_PASSWORD")          # optional if using key pair
SNOWFLAKE_ROLE      = os.getenv("SNOWFLAKE_ROLE", "RETAILPULSE_ENGINEER")
SNOWFLAKE_WAREHOUSE = os.getenv("SNOWFLAKE_WAREHOUSE", "WH_INGESTION")
SNOWFLAKE_DATABASE  = os.getenv("SNOWFLAKE_DATABASE", "RETAILPULSE_RAW")
SNOWFLAKE_SCHEMA    = os.getenv("SNOWFLAKE_SCHEMA", "OLIST")

# Private key auth (alternative to password)
SNOWFLAKE_PRIVATE_KEY_PATH       = os.getenv("SNOWFLAKE_PRIVATE_KEY_PATH")
SNOWFLAKE_PRIVATE_KEY_PASSPHRASE = os.getenv("SNOWFLAKE_PRIVATE_KEY_PASSPHRASE", "")

# ---------------------------------------------------------------------------
# Olist dataset
# ---------------------------------------------------------------------------

KAGGLE_USERNAME = os.getenv("KAGGLE_USERNAME", "")
KAGGLE_KEY      = os.getenv("KAGGLE_KEY", "")
KAGGLE_DATASET  = "olistbr/brazilian-ecommerce"

DATA_DIR = Path(__file__).parent.parent.parent / "data" / "olist"

# Mapping: local filename → Snowpipe stage subfolder → raw table name
OLIST_FILES = {
    "olist_orders_dataset.csv":         ("orders",      "ORDERS_RAW",         "PIPE_ORDERS"),
    "olist_customers_dataset.csv":      ("customers",   "CUSTOMERS_RAW",      "PIPE_CUSTOMERS"),
    "olist_order_items_dataset.csv":    ("order_items", "ORDER_ITEMS_RAW",    "PIPE_ORDER_ITEMS"),
    "olist_order_payments_dataset.csv": ("payments",    "ORDER_PAYMENTS_RAW", "PIPE_ORDER_PAYMENTS"),
    "olist_order_reviews_dataset.csv":  ("reviews",     "ORDER_REVIEWS_RAW",  "PIPE_ORDER_REVIEWS"),
    "olist_products_dataset.csv":       ("products",    "PRODUCTS_RAW",       "PIPE_PRODUCTS"),
    "olist_sellers_dataset.csv":        ("sellers",     "SELLERS_RAW",        "PIPE_SELLERS"),
    "olist_geolocation_dataset.csv":    ("geolocation", "GEOLOCATION_RAW",    "PIPE_GEOLOCATION"),
}

STAGE_NAME = "RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH"
