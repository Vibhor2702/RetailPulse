-- =============================================================================
-- RetailPulse Analytics Platform — Raw DDL for Olist Tables
-- Run as: RETAILPULSE_ENGINEER
-- Description: Landing tables for all 8 Olist CSV files. Columns match the
--   Olist dataset schema exactly. All columns are VARCHAR at this layer —
--   type casting happens in dbt staging models.
--   Source: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE DATABASE RETAILPULSE_RAW;
USE SCHEMA RETAILPULSE_RAW.OLIST;

-- ---------------------------------------------------------------------------
-- ORDERS (olist_orders_dataset.csv) — ~100k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.ORDERS_RAW (
    order_id                      VARCHAR(64)  NOT NULL,
    customer_id                   VARCHAR(64)  NOT NULL,
    order_status                  VARCHAR(20),
    order_purchase_timestamp      VARCHAR(30),
    order_approved_at             VARCHAR(30),
    order_delivered_carrier_date  VARCHAR(30),
    order_delivered_customer_date VARCHAR(30),
    order_estimated_delivery_date VARCHAR(30),
    _loaded_at                    TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- CUSTOMERS (olist_customers_dataset.csv) — ~100k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.CUSTOMERS_RAW (
    customer_id              VARCHAR(64)  NOT NULL,
    customer_unique_id       VARCHAR(64)  NOT NULL,
    customer_zip_code_prefix VARCHAR(10),
    customer_city            VARCHAR(100),
    customer_state           VARCHAR(5),
    _loaded_at               TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- ORDER ITEMS (olist_order_items_dataset.csv) — ~113k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.ORDER_ITEMS_RAW (
    order_id             VARCHAR(64)  NOT NULL,
    order_item_id        VARCHAR(10)  NOT NULL,
    product_id           VARCHAR(64)  NOT NULL,
    seller_id            VARCHAR(64)  NOT NULL,
    shipping_limit_date  VARCHAR(30),
    price                VARCHAR(20),
    freight_value        VARCHAR(20),
    _loaded_at           TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- ORDER PAYMENTS (olist_order_payments_dataset.csv) — ~104k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.ORDER_PAYMENTS_RAW (
    order_id              VARCHAR(64)  NOT NULL,
    payment_sequential    VARCHAR(5),
    payment_type          VARCHAR(30),
    payment_installments  VARCHAR(5),
    payment_value         VARCHAR(20),
    _loaded_at            TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- ORDER REVIEWS (olist_order_reviews_dataset.csv) — ~100k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.ORDER_REVIEWS_RAW (
    review_id                VARCHAR(64)  NOT NULL,
    order_id                 VARCHAR(64)  NOT NULL,
    review_score             VARCHAR(5),
    review_comment_title     VARCHAR(500),
    review_comment_message   VARCHAR(5000),
    review_creation_date     VARCHAR(30),
    review_answer_timestamp  VARCHAR(30),
    _loaded_at               TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- PRODUCTS (olist_products_dataset.csv) — ~33k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PRODUCTS_RAW (
    product_id                 VARCHAR(64)  NOT NULL,
    product_category_name      VARCHAR(200),
    product_name_lenght        VARCHAR(10),   -- intentional source typo preserved
    product_description_lenght VARCHAR(10),   -- intentional source typo preserved
    product_photos_qty         VARCHAR(5),
    product_weight_g           VARCHAR(15),
    product_length_cm          VARCHAR(10),
    product_height_cm          VARCHAR(10),
    product_width_cm           VARCHAR(10),
    _loaded_at                 TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- SELLERS (olist_sellers_dataset.csv) — ~3k rows
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.SELLERS_RAW (
    seller_id              VARCHAR(64)  NOT NULL,
    seller_zip_code_prefix VARCHAR(10),
    seller_city            VARCHAR(100),
    seller_state           VARCHAR(5),
    _loaded_at             TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- GEOLOCATION (olist_geolocation_dataset.csv) — ~1M rows (deduplication needed)
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.GEOLOCATION_RAW (
    geolocation_zip_code_prefix VARCHAR(10),
    geolocation_lat             VARCHAR(25),
    geolocation_lng             VARCHAR(25),
    geolocation_city            VARCHAR(100),
    geolocation_state           VARCHAR(5),
    _loaded_at                  TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- ---------------------------------------------------------------------------
-- Row count verification after ingestion
-- ---------------------------------------------------------------------------
-- SELECT 'orders'      AS tbl, COUNT(*) AS rows FROM ORDERS_RAW
-- UNION ALL SELECT 'customers',    COUNT(*) FROM CUSTOMERS_RAW
-- UNION ALL SELECT 'order_items',  COUNT(*) FROM ORDER_ITEMS_RAW
-- UNION ALL SELECT 'payments',     COUNT(*) FROM ORDER_PAYMENTS_RAW
-- UNION ALL SELECT 'reviews',      COUNT(*) FROM ORDER_REVIEWS_RAW
-- UNION ALL SELECT 'products',     COUNT(*) FROM PRODUCTS_RAW
-- UNION ALL SELECT 'sellers',      COUNT(*) FROM SELLERS_RAW
-- UNION ALL SELECT 'geolocation',  COUNT(*) FROM GEOLOCATION_RAW
-- ORDER BY 1;
