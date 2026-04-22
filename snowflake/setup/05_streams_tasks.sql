-- =============================================================================
-- RetailPulse Analytics Platform — Streams and Tasks (CDC Pipeline)
-- Run as: RETAILPULSE_ENGINEER
-- Description: Append-only stream on EVENTS_RAW + task graph to process
--   clickstream events into a cleaned, processed table every minute.
--   Task fires ONLY when stream has data (cost-efficient).
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE WAREHOUSE WH_INGESTION;
USE DATABASE RETAILPULSE_RAW;
USE SCHEMA RETAILPULSE_RAW.CLICKSTREAM;

-- ---------------------------------------------------------------------------
-- Processed (cleaned) clickstream table — task output
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.CLICKSTREAM.EVENTS_PROCESSED (
    event_id              VARCHAR(36)   NOT NULL,
    session_id            VARCHAR(36)   NOT NULL,
    customer_id           VARCHAR(36),
    event_type            VARCHAR(50)   NOT NULL,
    product_id            VARCHAR(36),
    event_timestamp       TIMESTAMP_TZ  NOT NULL,
    page_url              VARCHAR(1000),
    device_type           VARCHAR(20),
    raw_payload           VARIANT,
    _ingested_at          TIMESTAMP_TZ  NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    _processed_at         TIMESTAMP_TZ  NOT NULL DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- Append-only Stream: captures only INSERTs from EVENTS_RAW
-- Append-only is more efficient than standard stream for insert-only sources
-- ---------------------------------------------------------------------------

CREATE STREAM IF NOT EXISTS RETAILPULSE_RAW.CLICKSTREAM.STREAM_EVENTS_RAW
    ON TABLE RETAILPULSE_RAW.CLICKSTREAM.EVENTS_RAW
    APPEND_ONLY = TRUE
    COMMENT     = 'Captures new clickstream events for downstream processing';

-- ---------------------------------------------------------------------------
-- Task: Consume stream and insert into processed table
-- Schedule: every 1 minute, but fires ONLY when stream has data
-- This prevents unnecessary warehouse spin-up when no new events arrive
-- ---------------------------------------------------------------------------

CREATE TASK IF NOT EXISTS RETAILPULSE_RAW.CLICKSTREAM.TASK_PROCESS_EVENTS
    WAREHOUSE = WH_INGESTION
    SCHEDULE  = '1 MINUTE'
    WHEN      SYSTEM$STREAM_HAS_DATA('RETAILPULSE_RAW.CLICKSTREAM.STREAM_EVENTS_RAW')
    COMMENT   = 'Processes new clickstream events from STREAM_EVENTS_RAW into EVENTS_PROCESSED'
AS
    INSERT INTO RETAILPULSE_RAW.CLICKSTREAM.EVENTS_PROCESSED (
        event_id,
        session_id,
        customer_id,
        event_type,
        product_id,
        event_timestamp,
        page_url,
        device_type,
        raw_payload,
        _ingested_at,
        _processed_at
    )
    SELECT
        event_id,
        session_id,
        customer_id,
        LOWER(TRIM(event_type))   AS event_type,
        product_id,
        event_timestamp,
        page_url,
        LOWER(TRIM(device_type))  AS device_type,
        raw_payload,
        _ingested_at,
        CURRENT_TIMESTAMP()       AS _processed_at
    FROM RETAILPULSE_RAW.CLICKSTREAM.STREAM_EVENTS_RAW
    WHERE event_id IS NOT NULL
      AND event_timestamp IS NOT NULL;

-- Activate the task (tasks are created in SUSPENDED state by default)
ALTER TASK RETAILPULSE_RAW.CLICKSTREAM.TASK_PROCESS_EVENTS RESUME;

-- ---------------------------------------------------------------------------
-- Stream on ORDERS_RAW for future CDC use case (batch updates)
-- Standard stream (not append-only) to capture updates/deletes
-- ---------------------------------------------------------------------------

CREATE STREAM IF NOT EXISTS RETAILPULSE_RAW.OLIST.STREAM_ORDERS_RAW
    ON TABLE RETAILPULSE_RAW.OLIST.ORDERS_RAW
    COMMENT = 'Standard CDC stream on orders — captures inserts, updates, and deletes';

-- ---------------------------------------------------------------------------
-- Monitoring queries
-- ---------------------------------------------------------------------------
-- SHOW STREAMS IN SCHEMA RETAILPULSE_RAW.CLICKSTREAM;
-- SHOW TASKS IN SCHEMA RETAILPULSE_RAW.CLICKSTREAM;
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
--     TASK_NAME   => 'TASK_PROCESS_EVENTS',
--     RESULT_LIMIT => 10
-- ));
-- SELECT SYSTEM$STREAM_HAS_DATA('RETAILPULSE_RAW.CLICKSTREAM.STREAM_EVENTS_RAW');
