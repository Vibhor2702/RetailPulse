-- =============================================================================
-- RetailPulse Analytics Platform — Cortex Churn Risk Scoring
-- Run as: RETAILPULSE_ENGINEER (warehouse: WH_CORTEX)
-- Description: Uses SNOWFLAKE.CORTEX.CLASSIFY_TEXT() to assign a churn risk
--   label to customers based on their behavioral profile (days since last order,
--   order count, average review score, late delivery rate).
--   Results feed into dim_customers via dbt intermediate model.
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE WAREHOUSE WH_CORTEX;

-- ---------------------------------------------------------------------------
-- Test: Single customer churn risk classification
-- ---------------------------------------------------------------------------

SELECT
    SNOWFLAKE.CORTEX.CLASSIFY_TEXT(
        -- Customer behavioral summary as natural language
        'Customer profile: Last purchase was 187 days ago. Has placed 2 total orders. ' ||
        'Average review score: 2.5 out of 5. Experienced 1 late delivery out of 2 orders. ' ||
        'Total spend: $45.',

        -- Classes to classify into
        ['HIGH_CHURN_RISK', 'MEDIUM_CHURN_RISK', 'LOW_CHURN_RISK', 'LOYAL_CUSTOMER']
    ) AS churn_classification;

-- ---------------------------------------------------------------------------
-- Batch scoring: customer churn risk based on aggregated behavior
-- ---------------------------------------------------------------------------

WITH customer_profile AS (
    SELECT
        c.customer_unique_id,
        DATEDIFF('day', MAX(o.order_purchase_timestamp::TIMESTAMP_TZ), CURRENT_TIMESTAMP())
                                                         AS days_since_last_order,
        COUNT(DISTINCT o.order_id)                       AS total_orders,
        ROUND(AVG(r.review_score::FLOAT), 1)             AS avg_review_score,
        SUM(CASE WHEN o.order_delivered_customer_date::DATE >
                      o.order_estimated_delivery_date::DATE THEN 1 ELSE 0 END)
            ::FLOAT / NULLIF(COUNT(DISTINCT o.order_id), 0)
                                                         AS late_delivery_rate,
        SUM(oi.price::FLOAT + oi.freight_value::FLOAT)   AS total_spend
    FROM RETAILPULSE_RAW.OLIST.CUSTOMERS_RAW          AS c
    JOIN RETAILPULSE_RAW.OLIST.ORDERS_RAW             AS o  ON c.customer_id = o.customer_id
    LEFT JOIN RETAILPULSE_RAW.OLIST.ORDER_REVIEWS_RAW AS r  ON o.order_id = r.order_id
    LEFT JOIN RETAILPULSE_RAW.OLIST.ORDER_ITEMS_RAW   AS oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)
SELECT
    customer_unique_id,
    days_since_last_order,
    total_orders,
    avg_review_score,
    ROUND(late_delivery_rate * 100, 1) AS late_delivery_pct,
    ROUND(total_spend, 2)              AS total_spend,

    -- Build natural language profile for classification
    CONCAT(
        'Customer placed ', total_orders, ' order(s). ',
        'Last purchase: ', days_since_last_order, ' days ago. ',
        'Average review score: ', COALESCE(avg_review_score::VARCHAR, 'unknown'), '/5. ',
        'Late delivery rate: ', ROUND(late_delivery_rate * 100, 0), '%. ',
        'Total spend: $', ROUND(total_spend, 0), '.'
    )                                  AS profile_text,

    -- Cortex classification
    SNOWFLAKE.CORTEX.CLASSIFY_TEXT(
        CONCAT(
            'Customer placed ', total_orders, ' order(s). ',
            'Last purchase: ', days_since_last_order, ' days ago. ',
            'Average review score: ', COALESCE(avg_review_score::VARCHAR, 'unknown'), '/5. ',
            'Late delivery rate: ', ROUND(late_delivery_rate * 100, 0), '%. ',
            'Total spend: $', ROUND(total_spend, 0), '.'
        ),
        ['HIGH_CHURN_RISK', 'MEDIUM_CHURN_RISK', 'LOW_CHURN_RISK', 'LOYAL_CUSTOMER']
    ):label::VARCHAR                   AS churn_risk_label,

    SNOWFLAKE.CORTEX.CLASSIFY_TEXT(
        CONCAT(
            'Customer placed ', total_orders, ' order(s). ',
            'Last purchase: ', days_since_last_order, ' days ago. ',
            'Average review score: ', COALESCE(avg_review_score::VARCHAR, 'unknown'), '/5. ',
            'Late delivery rate: ', ROUND(late_delivery_rate * 100, 0), '%. ',
            'Total spend: $', ROUND(total_spend, 0), '.'
        ),
        ['HIGH_CHURN_RISK', 'MEDIUM_CHURN_RISK', 'LOW_CHURN_RISK', 'LOYAL_CUSTOMER']
    ):score::FLOAT                     AS churn_risk_score

FROM customer_profile
LIMIT 100;  -- limit for exploratory run; remove for full backfill
