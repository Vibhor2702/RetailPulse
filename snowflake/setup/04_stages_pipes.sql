-- =============================================================================
-- RetailPulse Analytics Platform — Internal Stages and Snowpipe Definitions
-- Run as: RETAILPULSE_ENGINEER
-- Description: Batch ingestion via internal named stage + REST-triggered Snowpipe.
--   REST trigger chosen over auto-ingest to avoid external cloud storage dependency.
--   (See ADR: adr_004_snowpipe_rest_vs_autoingest.md)
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE WAREHOUSE WH_INGESTION;
USE DATABASE RETAILPULSE_RAW;
USE SCHEMA RETAILPULSE_RAW.OLIST;

-- ---------------------------------------------------------------------------
-- File Format: CSV with standard Olist encoding
-- ---------------------------------------------------------------------------

CREATE FILE FORMAT IF NOT EXISTS RETAILPULSE_RAW.OLIST.CSV_FORMAT
    TYPE                        = 'CSV'
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    SKIP_HEADER                 = 1
    NULL_IF                     = ('NULL', 'null', '')
    EMPTY_FIELD_AS_NULL         = TRUE
    DATE_FORMAT                 = 'AUTO'
    TIMESTAMP_FORMAT            = 'AUTO'
    TRIM_SPACE                  = TRUE;

-- ---------------------------------------------------------------------------
-- Internal Stage: landing zone for Olist CSV files PUT via Python ingestion
-- ---------------------------------------------------------------------------

CREATE STAGE IF NOT EXISTS RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    COMMENT     = 'Internal stage — Olist CSVs uploaded via Python snowflake-connector PUT command';

-- ---------------------------------------------------------------------------
-- Snowpipe Definitions: one pipe per Olist source table
-- AUTO_INGEST = FALSE → triggered via REST API (ingestion/batch/trigger_snowpipe.py)
-- ---------------------------------------------------------------------------

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_ORDERS
    AUTO_INGEST = FALSE
    COMMENT     = 'Loads olist_orders_dataset.csv into ORDERS_RAW'
AS
    COPY INTO RETAILPULSE_RAW.OLIST.ORDERS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/orders/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_CUSTOMERS
    AUTO_INGEST = FALSE
    COMMENT     = 'Loads olist_customers_dataset.csv into CUSTOMERS_RAW'
AS
    COPY INTO RETAILPULSE_RAW.OLIST.CUSTOMERS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/customers/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_ORDER_ITEMS
    AUTO_INGEST = FALSE
AS
    COPY INTO RETAILPULSE_RAW.OLIST.ORDER_ITEMS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/order_items/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_ORDER_PAYMENTS
    AUTO_INGEST = FALSE
AS
    COPY INTO RETAILPULSE_RAW.OLIST.ORDER_PAYMENTS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/payments/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_ORDER_REVIEWS
    AUTO_INGEST = FALSE
AS
    COPY INTO RETAILPULSE_RAW.OLIST.ORDER_REVIEWS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/reviews/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_PRODUCTS
    AUTO_INGEST = FALSE
AS
    COPY INTO RETAILPULSE_RAW.OLIST.PRODUCTS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/products/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_SELLERS
    AUTO_INGEST = FALSE
AS
    COPY INTO RETAILPULSE_RAW.OLIST.SELLERS_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/sellers/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

CREATE PIPE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PIPE_GEOLOCATION
    AUTO_INGEST = FALSE
AS
    COPY INTO RETAILPULSE_RAW.OLIST.GEOLOCATION_RAW
    FROM @RETAILPULSE_RAW.OLIST.STG_OLIST_BATCH/geolocation/
    FILE_FORMAT = (FORMAT_NAME = 'RETAILPULSE_RAW.OLIST.CSV_FORMAT')
    ON_ERROR    = 'CONTINUE';

-- ---------------------------------------------------------------------------
-- Pipe status verification query (run after uploading files)
-- ---------------------------------------------------------------------------
-- SELECT SYSTEM$PIPE_STATUS('RETAILPULSE_RAW.OLIST.PIPE_ORDERS');
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
--     TABLE_NAME   => 'RETAILPULSE_RAW.OLIST.ORDERS_RAW',
--     START_TIME   => DATEADD('hours', -1, CURRENT_TIMESTAMP())
-- ));
