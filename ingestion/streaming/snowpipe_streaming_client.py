"""
RetailPulse — Snowpipe Streaming Client

Wraps the Snowflake Ingest SDK (snowflake-ingest) to open a channel on the
EVENTS_RAW table and batch-insert clickstream event rows.

Key concepts:
  - Channel: a named, ordered write path into a single table
  - Rows: Python dicts with UPPERCASE column names matching the table schema
  - Offset token: used by the SDK for exactly-once delivery guarantees

Reference:
    https://docs.snowflake.com/en/user-guide/data-load-snowpipe-streaming-overview
    https://github.com/snowflakedb/snowflake-ingest-python
"""

from __future__ import annotations

import logging
import os
import time
from pathlib import Path
from typing import Any

from dotenv import load_dotenv

load_dotenv(Path(__file__).parent.parent.parent / ".env")

log = logging.getLogger(__name__)

# Target table configuration
TARGET_DATABASE = "RETAILPULSE_RAW"
TARGET_SCHEMA   = "CLICKSTREAM"
TARGET_TABLE    = "EVENTS_RAW"
CHANNEL_NAME    = "RETAILPULSE_CLICKSTREAM_CH1"

BATCH_SIZE = 100        # rows per insert call
MAX_RETRIES = 3
RETRY_DELAY = 2.0       # seconds between retries


class StreamingClient:
    """Manages a Snowpipe Streaming channel for clickstream event insertion."""

    def __init__(self) -> None:
        self._channel = None
        self._client = None
        self._row_offset = 0

    def open(self) -> None:
        """Open the Snowpipe Streaming channel. Call before inserting rows."""
        try:
            from snowflake.ingest import SnowflakeStreamingIngestClient
        except ImportError:
            raise ImportError(
                "Install snowflake-ingest: pip install snowflake-ingest>=2.1.0"
            )

        account  = os.environ["SNOWFLAKE_ACCOUNT"]
        user     = os.environ["SNOWFLAKE_USER"]
        role     = os.environ.get("SNOWFLAKE_ROLE", "RETAILPULSE_ENGINEER")
        key_path = os.environ.get("SNOWFLAKE_PRIVATE_KEY_PATH")

        if not key_path:
            raise EnvironmentError(
                "SNOWFLAKE_PRIVATE_KEY_PATH is required for Snowpipe Streaming. "
                "Snowpipe Streaming uses key-pair auth, not username/password."
            )

        with open(key_path, "r") as f:
            private_key_str = f.read()

        self._client = SnowflakeStreamingIngestClient(
            name="retailpulse-streaming-client",
            account=account,
            user=user,
            private_key=private_key_str,
            role=role,
        )

        self._channel = self._client.open_channel(
            name=CHANNEL_NAME,
            database=TARGET_DATABASE,
            schema=TARGET_SCHEMA,
            table=TARGET_TABLE,
        )

        log.info(
            f"Opened Snowpipe Streaming channel '{CHANNEL_NAME}' "
            f"→ {TARGET_DATABASE}.{TARGET_SCHEMA}.{TARGET_TABLE}"
        )

    def insert_rows(self, rows: list[dict[str, Any]]) -> None:
        """
        Insert a batch of rows into the channel.

        Args:
            rows: List of dicts with UPPERCASE keys matching EVENTS_RAW columns.
        """
        if not self._channel:
            raise RuntimeError("Channel not open. Call open() first.")

        # Process in sub-batches for throughput control
        for i in range(0, len(rows), BATCH_SIZE):
            batch = rows[i : i + BATCH_SIZE]
            offset_token = f"offset_{self._row_offset}_{int(time.time() * 1000)}"

            for attempt in range(1, MAX_RETRIES + 1):
                try:
                    errors = self._channel.insert_rows(
                        rows=batch,
                        offset_token=offset_token,
                    )
                    if errors:
                        for error in errors:
                            log.warning(f"Row insert error: {error}")
                    self._row_offset += len(batch)
                    log.debug(f"Inserted {len(batch)} rows (offset={self._row_offset})")
                    break
                except Exception as exc:
                    if attempt == MAX_RETRIES:
                        log.error(f"Failed to insert batch after {MAX_RETRIES} attempts: {exc}")
                        raise
                    log.warning(f"Insert attempt {attempt} failed: {exc}. Retrying in {RETRY_DELAY}s...")
                    time.sleep(RETRY_DELAY)

    def get_latest_committed_offset(self) -> str | None:
        """Return the latest committed offset token for monitoring."""
        if not self._channel:
            return None
        return self._channel.get_latest_committed_offset_token()

    def close(self) -> None:
        """Close the channel and client gracefully."""
        if self._channel:
            self._channel.close()
            log.info(f"Closed channel '{CHANNEL_NAME}' (total rows: {self._row_offset})")
        if self._client:
            self._client.close()
