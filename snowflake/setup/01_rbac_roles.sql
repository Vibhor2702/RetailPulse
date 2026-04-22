-- =============================================================================
-- RetailPulse Analytics Platform — RBAC Role Hierarchy
-- Run as: ACCOUNTADMIN (for role creation) then SYSADMIN (for grants)
-- Description: Principle of least privilege. Each role inherits from its parent.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ---------------------------------------------------------------------------
-- Role Hierarchy:
--
--   ACCOUNTADMIN
--   └── SYSADMIN
--       └── RETAILPULSE_ADMIN           ← platform owner
--           ├── RETAILPULSE_ENGINEER    ← data engineers (dbt runs, ingestion)
--           │   ├── RETAILPULSE_DEV     ← developer sandbox access
--           │   └── RETAILPULSE_CI      ← GitHub Actions service account
--           ├── RETAILPULSE_ANALYST     ← read-only on prod marts
--           └── RETAILPULSE_PROD_DEPLOY ← production promotion only
-- ---------------------------------------------------------------------------

CREATE ROLE IF NOT EXISTS RETAILPULSE_ADMIN       COMMENT = 'Full platform admin — owns all databases and warehouses';
CREATE ROLE IF NOT EXISTS RETAILPULSE_ENGINEER    COMMENT = 'Data engineers — dbt runs, ingestion, DDL on non-prod';
CREATE ROLE IF NOT EXISTS RETAILPULSE_DEV         COMMENT = 'Developer sandbox — read raw, full access to own DEV schema';
CREATE ROLE IF NOT EXISTS RETAILPULSE_CI          COMMENT = 'GitHub Actions service account — slim CI and staging deploys';
CREATE ROLE IF NOT EXISTS RETAILPULSE_ANALYST     COMMENT = 'BI analysts — SELECT on all PROD mart tables';
CREATE ROLE IF NOT EXISTS RETAILPULSE_PROD_DEPLOY COMMENT = 'Production promotion — manual gate, requires MFA';

-- Wire the hierarchy
GRANT ROLE RETAILPULSE_DEV          TO ROLE RETAILPULSE_ENGINEER;
GRANT ROLE RETAILPULSE_CI           TO ROLE RETAILPULSE_ENGINEER;
GRANT ROLE RETAILPULSE_ENGINEER     TO ROLE RETAILPULSE_ADMIN;
GRANT ROLE RETAILPULSE_ANALYST      TO ROLE RETAILPULSE_ADMIN;
GRANT ROLE RETAILPULSE_PROD_DEPLOY  TO ROLE RETAILPULSE_ADMIN;
GRANT ROLE RETAILPULSE_ADMIN        TO ROLE SYSADMIN;

-- ---------------------------------------------------------------------------
-- Warehouse grants
-- ---------------------------------------------------------------------------

GRANT USAGE ON WAREHOUSE WH_INGESTION       TO ROLE RETAILPULSE_ENGINEER;
GRANT USAGE ON WAREHOUSE WH_TRANSFORM       TO ROLE RETAILPULSE_ENGINEER;
GRANT USAGE ON WAREHOUSE WH_TRANSFORM       TO ROLE RETAILPULSE_CI;
GRANT USAGE ON WAREHOUSE WH_TRANSFORM_PROD  TO ROLE RETAILPULSE_PROD_DEPLOY;
GRANT USAGE ON WAREHOUSE WH_ANALYTICS       TO ROLE RETAILPULSE_ANALYST;
GRANT USAGE ON WAREHOUSE WH_CORTEX          TO ROLE RETAILPULSE_ENGINEER;
GRANT USAGE ON WAREHOUSE WH_CORTEX          TO ROLE RETAILPULSE_PROD_DEPLOY;

-- Admin gets all warehouses
GRANT ALL ON WAREHOUSE WH_INGESTION       TO ROLE RETAILPULSE_ADMIN;
GRANT ALL ON WAREHOUSE WH_TRANSFORM       TO ROLE RETAILPULSE_ADMIN;
GRANT ALL ON WAREHOUSE WH_TRANSFORM_PROD  TO ROLE RETAILPULSE_ADMIN;
GRANT ALL ON WAREHOUSE WH_ANALYTICS       TO ROLE RETAILPULSE_ADMIN;
GRANT ALL ON WAREHOUSE WH_CORTEX          TO ROLE RETAILPULSE_ADMIN;

-- ---------------------------------------------------------------------------
-- NOTE: Database + schema grants are in 02_databases_schemas.sql
-- after the databases are created.
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- Assign roles to your user (replace YOUR_USERNAME)
-- ---------------------------------------------------------------------------

-- GRANT ROLE RETAILPULSE_ADMIN    TO USER YOUR_USERNAME;
-- GRANT ROLE RETAILPULSE_ENGINEER TO USER YOUR_USERNAME;
-- GRANT ROLE RETAILPULSE_ANALYST  TO USER YOUR_USERNAME;

-- For CI service account (create a separate user for GitHub Actions):
-- CREATE USER IF NOT EXISTS SVC_RETAILPULSE_CI
--     DEFAULT_ROLE      = RETAILPULSE_CI
--     DEFAULT_WAREHOUSE = WH_TRANSFORM
--     MUST_CHANGE_PASSWORD = FALSE;
-- GRANT ROLE RETAILPULSE_CI TO USER SVC_RETAILPULSE_CI;
