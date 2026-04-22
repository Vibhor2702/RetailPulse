-- =============================================================================
-- RetailPulse Analytics Platform — Admin Bootstrap
-- Run as: ACCOUNTADMIN
-- Description: Top-level infrastructure setup. Idempotent (CREATE IF NOT EXISTS).
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ---------------------------------------------------------------------------
-- Warehouses: one per workload class to prevent contention + enable cost tracking
-- ---------------------------------------------------------------------------

-- Ingestion workloads: Snowpipe callbacks, Tasks, batch loader scripts
CREATE WAREHOUSE IF NOT EXISTS WH_INGESTION
    WAREHOUSE_SIZE         = 'XSMALL'
    AUTO_SUSPEND           = 60
    AUTO_RESUME            = TRUE
    INITIALLY_SUSPENDED    = TRUE
    ENABLE_QUERY_ACCELERATION = FALSE
    COMMENT = 'Snowpipe + Snowflake Tasks + batch ingestion scripts';

-- dbt dev/staging runs (developers, CI)
CREATE WAREHOUSE IF NOT EXISTS WH_TRANSFORM
    WAREHOUSE_SIZE         = 'SMALL'
    AUTO_SUSPEND           = 120
    AUTO_RESUME            = TRUE
    INITIALLY_SUSPENDED    = TRUE
    MAX_CLUSTER_COUNT      = 1
    COMMENT = 'dbt transformation runs — dev and staging targets';

-- dbt production runs (larger to reduce run time)
CREATE WAREHOUSE IF NOT EXISTS WH_TRANSFORM_PROD
    WAREHOUSE_SIZE         = 'MEDIUM'
    AUTO_SUSPEND           = 120
    AUTO_RESUME            = TRUE
    INITIALLY_SUSPENDED    = TRUE
    MAX_CLUSTER_COUNT      = 2
    COMMENT = 'dbt production mart runs — medium for full-refresh dims';

-- BI queries and Streamlit in Snowflake
CREATE WAREHOUSE IF NOT EXISTS WH_ANALYTICS
    WAREHOUSE_SIZE         = 'SMALL'
    AUTO_SUSPEND           = 60
    AUTO_RESUME            = TRUE
    INITIALLY_SUSPENDED    = TRUE
    COMMENT = 'Streamlit dashboards and analyst ad-hoc queries';

-- Snowflake Cortex AI functions (sentiment, LLM classification)
-- Medium required for LLM function throughput
CREATE WAREHOUSE IF NOT EXISTS WH_CORTEX
    WAREHOUSE_SIZE         = 'MEDIUM'
    AUTO_SUSPEND           = 60
    AUTO_RESUME            = TRUE
    INITIALLY_SUSPENDED    = TRUE
    COMMENT = 'Snowflake Cortex AI function execution (SENTIMENT, COMPLETE, CLASSIFY_TEXT)';

-- ---------------------------------------------------------------------------
-- Resource Monitor: prevent runaway costs (adjust budget to your trial limits)
-- ---------------------------------------------------------------------------

CREATE RESOURCE MONITOR IF NOT EXISTS RM_RETAILPULSE
    WITH CREDIT_QUOTA = 50
    FREQUENCY        = MONTHLY
    START_TIMESTAMP  = IMMEDIATELY
    TRIGGERS
        ON 75  PERCENT DO NOTIFY
        ON 90  PERCENT DO NOTIFY
        ON 100 PERCENT DO SUSPEND;

ALTER WAREHOUSE WH_INGESTION       SET RESOURCE_MONITOR = RM_RETAILPULSE;
ALTER WAREHOUSE WH_TRANSFORM       SET RESOURCE_MONITOR = RM_RETAILPULSE;
ALTER WAREHOUSE WH_TRANSFORM_PROD  SET RESOURCE_MONITOR = RM_RETAILPULSE;
ALTER WAREHOUSE WH_ANALYTICS       SET RESOURCE_MONITOR = RM_RETAILPULSE;
ALTER WAREHOUSE WH_CORTEX          SET RESOURCE_MONITOR = RM_RETAILPULSE;
