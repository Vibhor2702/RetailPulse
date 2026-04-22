"""
RetailPulse — Trigger Snowpipe via REST API

Calls Snowflake's Snowpipe REST API to insert the staged files into raw tables.
Uses JWT authentication (Snowflake's recommended auth for Snowpipe REST).

Usage:
    python ingestion/batch/trigger_snowpipe.py

Documentation:
    https://docs.snowflake.com/en/user-guide/data-load-snowpipe-rest-apis
"""

import os
import time
import logging
import datetime
from pathlib import Path

import jwt
import requests
import snowflake.connector
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.backends import default_backend

from config import (
    SNOWFLAKE_ACCOUNT,
    SNOWFLAKE_USER,
    SNOWFLAKE_PRIVATE_KEY_PATH,
    SNOWFLAKE_PRIVATE_KEY_PASSPHRASE,
    OLIST_FILES,
    STAGE_NAME,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
log = logging.getLogger(__name__)

SNOWPIPE_API_BASE = f"https://{SNOWFLAKE_ACCOUNT}.snowflakecomputing.com/v1/data/pipes"


def load_private_key() -> bytes:
    """Load RSA private key for JWT auth."""
    key_path = Path(SNOWFLAKE_PRIVATE_KEY_PATH)
    if not key_path.exists():
        raise FileNotFoundError(
            f"Private key not found at {key_path}. "
            "Set SNOWFLAKE_PRIVATE_KEY_PATH or use password auth for upload_to_stage.py."
        )

    with open(key_path, "rb") as f:
        private_key = serialization.load_pem_private_key(
            f.read(),
            password=SNOWFLAKE_PRIVATE_KEY_PASSPHRASE.encode() or None,
            backend=default_backend(),
        )
    return private_key.private_bytes(
        serialization.Encoding.DER,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )


def generate_jwt(account: str, user: str, private_key_der: bytes) -> str:
    """Generate a short-lived JWT for Snowpipe REST API authentication."""
    qualified_user = f"{account.upper()}.{user.upper()}"
    now = datetime.datetime.utcnow()
    payload = {
        "iss": qualified_user,
        "sub": qualified_user,
        "iat": now,
        "exp": now + datetime.timedelta(minutes=59),
    }
    return jwt.encode(payload, private_key_der, algorithm="RS256")


def trigger_pipe(pipe_fqn: str, staged_files: list[str], jwt_token: str) -> dict:
    """Call Snowpipe insertFiles REST endpoint for a single pipe."""
    url = f"{SNOWPIPE_API_BASE}/{pipe_fqn.replace('.', '%2F')}/insertFiles"
    headers = {
        "Authorization": f"Bearer {jwt_token}",
        "Content-Type": "application/json",
        "Accept": "application/json",
    }
    payload = {"files": [{"path": f} for f in staged_files]}

    response = requests.post(url, json=payload, headers=headers, timeout=30)
    response.raise_for_status()
    return response.json()


def get_pipe_status(pipe_fqn: str, jwt_token: str) -> dict:
    """Poll Snowpipe insertReport for load status."""
    url = f"{SNOWPIPE_API_BASE}/{pipe_fqn.replace('.', '%2F')}/insertReport"
    headers = {"Authorization": f"Bearer {jwt_token}"}
    response = requests.get(url, headers=headers, timeout=30)
    response.raise_for_status()
    return response.json()


def trigger_all_pipes() -> None:
    private_key_der = load_private_key()
    jwt_token = generate_jwt(SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER, private_key_der)

    for filename, (stage_subfolder, table_name, pipe_name) in OLIST_FILES.items():
        pipe_fqn = f"RETAILPULSE_RAW.OLIST.{pipe_name}"
        staged_file = f"{stage_subfolder}/{filename}.gz"  # Snowflake adds .gz after PUT

        log.info(f"Triggering {pipe_fqn} for {staged_file}...")
        try:
            result = trigger_pipe(pipe_fqn, [staged_file], jwt_token)
            log.info(f"  Response: {result}")
        except requests.HTTPError as e:
            log.error(f"  Failed to trigger {pipe_fqn}: {e.response.text}")

    log.info("\nWaiting 30 seconds for Snowpipe to process...")
    time.sleep(30)

    log.info("\nChecking pipe status...")
    for _, (_, _, pipe_name) in OLIST_FILES.items():
        pipe_fqn = f"RETAILPULSE_RAW.OLIST.{pipe_name}"
        try:
            status = get_pipe_status(pipe_fqn, jwt_token)
            files = status.get("files", [])
            log.info(f"  {pipe_name}: {len(files)} files reported")
        except requests.HTTPError as e:
            log.error(f"  Status check failed for {pipe_name}: {e}")


if __name__ == "__main__":
    if not SNOWFLAKE_PRIVATE_KEY_PATH:
        log.warning(
            "SNOWFLAKE_PRIVATE_KEY_PATH not set. "
            "Snowpipe REST requires JWT auth (key pair). "
            "Alternatively, use SYSTEM$PIPE_STATUS in Snowflake UI to verify ingestion."
        )
    else:
        trigger_all_pipes()
        log.info("Done. Verify row counts with: make run (dbt source freshness)")
