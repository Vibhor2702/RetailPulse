"""
RetailPulse — Upload Olist CSVs to Snowflake Internal Stage

Uses the Snowflake Connector's PUT command to upload CSV files from local
disk to the internal named stage. Files are uploaded in parallel per-file
and compressed automatically by the connector.

Usage:
    python ingestion/batch/upload_to_stage.py

Prerequisite: Run download_olist.py first.
"""

import logging
from pathlib import Path

import snowflake.connector

from config import (
    SNOWFLAKE_ACCOUNT,
    SNOWFLAKE_USER,
    SNOWFLAKE_PASSWORD,
    SNOWFLAKE_ROLE,
    SNOWFLAKE_WAREHOUSE,
    SNOWFLAKE_DATABASE,
    SNOWFLAKE_SCHEMA,
    DATA_DIR,
    OLIST_FILES,
    STAGE_NAME,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
log = logging.getLogger(__name__)


def get_connection() -> snowflake.connector.SnowflakeConnection:
    return snowflake.connector.connect(
        account=SNOWFLAKE_ACCOUNT,
        user=SNOWFLAKE_USER,
        password=SNOWFLAKE_PASSWORD,
        role=SNOWFLAKE_ROLE,
        warehouse=SNOWFLAKE_WAREHOUSE,
        database=SNOWFLAKE_DATABASE,
        schema=SNOWFLAKE_SCHEMA,
    )


def upload_files(conn: snowflake.connector.SnowflakeConnection) -> None:
    cursor = conn.cursor()
    total = len(OLIST_FILES)

    for i, (filename, (stage_subfolder, _, _)) in enumerate(OLIST_FILES.items(), 1):
        local_path = DATA_DIR / filename
        if not local_path.exists():
            log.warning(f"[{i}/{total}] SKIPPED (not found): {filename}")
            continue

        stage_path = f"@{STAGE_NAME}/{stage_subfolder}/"
        # Windows paths need forward slashes for Snowflake PUT
        local_uri = local_path.as_posix()

        log.info(f"[{i}/{total}] PUT {filename} → {stage_path}")
        result = cursor.execute(
            f"PUT 'file://{local_uri}' '{stage_path}' "
            f"AUTO_COMPRESS=TRUE OVERWRITE=TRUE PARALLEL=4"
        ).fetchall()

        for row in result:
            status = row[6]  # STATUS column
            if status != "UPLOADED":
                log.warning(f"  Unexpected status: {row}")
            else:
                log.info(f"  {filename} → {status} ({row[3]} bytes → {row[4]} compressed)")

    cursor.close()


def verify_stage(conn: snowflake.connector.SnowflakeConnection) -> None:
    """List stage contents to confirm upload."""
    cursor = conn.cursor()
    rows = cursor.execute(f"LIST @{STAGE_NAME}").fetchall()
    log.info(f"\nStage contents ({len(rows)} files):")
    for row in rows:
        name, size, _, last_modified = row[0], row[1], row[2], row[3]
        log.info(f"  {name}  ({size:,} bytes)  {last_modified}")
    cursor.close()


if __name__ == "__main__":
    log.info("Connecting to Snowflake...")
    with get_connection() as conn:
        upload_files(conn)
        verify_stage(conn)

    log.info("Upload complete. Run trigger_snowpipe.py next.")
