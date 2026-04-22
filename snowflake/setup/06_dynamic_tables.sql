-- =============================================================================
-- RetailPulse Analytics Platform — Dynamic Tables
-- Run as: RETAILPULSE_ENGINEER
-- Description: Declarative, auto-refreshing aggregations for near-real-time
--   analytics in the Streamlit dashboard. TARGET_LAG = '5 minutes' means
--   Snowflake auto-refreshes the table as new data arrives.
--   No manual task orchestration required.
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE WAREHOUSE WH_INGESTION;
USE DATABASE RETAILPULSE_PROD;
USE SCHEMA RETAILPULSE_PROD.CORE;

-- ---------------------------------------------------------------------------
-- Real-Time Order Metrics: 5-minute lag aggregation for live dashboard
-- Source: EVENTS_PROCESSED (written by TASK_PROCESS_EVENTS)
-- Consumed by: Streamlit page 4 — Real-Time Orders
-- ---------------------------------------------------------------------------

CREATE DYNAMIC TABLE IF NOT EXISTS RETAILPULSE_PROD.CORE.RT_ORDER_METRICS
    TARGET_LAG  = '5 minutes'
    WAREHOUSE   = WH_INGESTION
    COMMENT     = 'Near-real-time clickstream KPIs — refreshed every 5 minutes for Streamlit dashboard'
AS
    SELECT
        DATE_TRUNC('hour', event_timestamp)               AS hour_bucket,
        TO_DATE(event_timestamp)                          AS event_date,
        device_type,
        COUNT(DISTINCT session_id)                        AS active_sessions,
        COUNT(DISTINCT customer_id)                       AS active_customers,
        COUNT(CASE WHEN event_type = 'page_view'    THEN 1 END) AS page_views,
        COUNT(CASE WHEN event_type = 'add_to_cart'  THEN 1 END) AS cart_adds,
        COUNT(CASE WHEN event_type = 'remove_from_cart' THEN 1 END) AS cart_removes,
        COUNT(CASE WHEN event_type = 'checkout'     THEN 1 END) AS checkouts,
        COUNT(CASE WHEN event_type = 'purchase'     THEN 1 END) AS purchases,
        ZEROIFNULL(
            COUNT(CASE WHEN event_type = 'purchase' THEN 1 END)::FLOAT
            / NULLIF(COUNT(CASE WHEN event_type = 'add_to_cart' THEN 1 END), 0)
        )                                                 AS cart_to_purchase_rate
    FROM RETAILPULSE_RAW.CLICKSTREAM.EVENTS_PROCESSED
    WHERE event_timestamp >= DATEADD('day', -7, CURRENT_TIMESTAMP())
    GROUP BY 1, 2, 3;

-- ---------------------------------------------------------------------------
-- Real-Time Funnel Summary: today's funnel at a glance
-- ---------------------------------------------------------------------------

CREATE DYNAMIC TABLE IF NOT EXISTS RETAILPULSE_PROD.CORE.RT_FUNNEL_TODAY
    TARGET_LAG  = '5 minutes'
    WAREHOUSE   = WH_INGESTION
    COMMENT     = 'Today-only funnel summary for Streamlit real-time page'
AS
    SELECT
        event_type,
        COUNT(DISTINCT session_id)  AS sessions,
        COUNT(*)                    AS event_count
    FROM RETAILPULSE_RAW.CLICKSTREAM.EVENTS_PROCESSED
    WHERE TO_DATE(event_timestamp) = CURRENT_DATE()
    GROUP BY 1;

-- ---------------------------------------------------------------------------
-- Grants for Streamlit (analyst role)
-- ---------------------------------------------------------------------------

GRANT SELECT ON RETAILPULSE_PROD.CORE.RT_ORDER_METRICS TO ROLE RETAILPULSE_ANALYST;
GRANT SELECT ON RETAILPULSE_PROD.CORE.RT_FUNNEL_TODAY  TO ROLE RETAILPULSE_ANALYST;

-- ---------------------------------------------------------------------------
-- Monitoring
-- ---------------------------------------------------------------------------
-- SHOW DYNAMIC TABLES IN SCHEMA RETAILPULSE_PROD.CORE;
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(
--     NAME => 'RT_ORDER_METRICS'
-- ));
