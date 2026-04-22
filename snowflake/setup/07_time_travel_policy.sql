-- =============================================================================
-- RetailPulse Analytics Platform — Time Travel Configuration
-- Run as: RETAILPULSE_ADMIN
-- Description: Extended time travel on production facts for auditing and
--   point-in-time recovery. Minimized on raw/dev schemas to control storage costs.
--   Snowflake default = 1 day for Standard edition, 90 days for Enterprise.
-- =============================================================================

USE ROLE RETAILPULSE_ADMIN;

-- ---------------------------------------------------------------------------
-- Production fact tables: 90-day retention for audit and recovery
-- Run AFTER dbt has created these tables in prod
-- ---------------------------------------------------------------------------

-- ALTER TABLE RETAILPULSE_PROD.CORE.FCT_ORDERS       SET DATA_RETENTION_TIME_IN_DAYS = 90;
-- ALTER TABLE RETAILPULSE_PROD.CORE.FCT_ORDER_ITEMS  SET DATA_RETENTION_TIME_IN_DAYS = 90;
-- ALTER TABLE RETAILPULSE_PROD.CORE.FCT_PAYMENTS     SET DATA_RETENTION_TIME_IN_DAYS = 90;
-- ALTER TABLE RETAILPULSE_PROD.CORE.FCT_REVIEWS      SET DATA_RETENTION_TIME_IN_DAYS = 90;

-- ---------------------------------------------------------------------------
-- Snapshots: 90-day retention for SCD2 history integrity
-- ---------------------------------------------------------------------------

-- ALTER TABLE RETAILPULSE_TRANSFORM.SNAPSHOTS.SCD_SELLERS         SET DATA_RETENTION_TIME_IN_DAYS = 90;
-- ALTER TABLE RETAILPULSE_TRANSFORM.SNAPSHOTS.SCD_PRODUCT_PRICING  SET DATA_RETENTION_TIME_IN_DAYS = 90;

-- ---------------------------------------------------------------------------
-- Dimension tables: standard 7 days (smaller, full-refresh, recovery is fast)
-- ---------------------------------------------------------------------------

-- ALTER SCHEMA RETAILPULSE_PROD.CORE SET DATA_RETENTION_TIME_IN_DAYS = 7;

-- ---------------------------------------------------------------------------
-- Transform schemas: minimal (these are rebuilt on every dbt run)
-- ---------------------------------------------------------------------------

ALTER SCHEMA RETAILPULSE_TRANSFORM.STAGING      SET DATA_RETENTION_TIME_IN_DAYS = 1;
ALTER SCHEMA RETAILPULSE_TRANSFORM.INTERMEDIATE  SET DATA_RETENTION_TIME_IN_DAYS = 0;
ALTER SCHEMA RETAILPULSE_TRANSFORM.CI            SET DATA_RETENTION_TIME_IN_DAYS = 0;

-- ---------------------------------------------------------------------------
-- Time Travel usage examples
-- ---------------------------------------------------------------------------

-- Recover accidentally deleted rows from fct_orders:
-- SELECT * FROM RETAILPULSE_PROD.CORE.FCT_ORDERS
--     AT (OFFSET => -3600)  -- 1 hour ago
-- MINUS
-- SELECT * FROM RETAILPULSE_PROD.CORE.FCT_ORDERS;

-- Compare yesterday's mart to today's (data drift detection):
-- SELECT COUNT(*) FROM RETAILPULSE_PROD.CORE.FCT_ORDERS
--     AT (TIMESTAMP => DATEADD('day', -1, CURRENT_TIMESTAMP()));

-- Create a zero-copy clone of prod for debugging:
-- CREATE OR REPLACE DATABASE RETAILPULSE_PROD_CLONE
--     CLONE RETAILPULSE_PROD
--     AT (OFFSET => -3600);
-- DROP DATABASE RETAILPULSE_PROD_CLONE;  -- clean up after debugging
