-- mkt_customer_cohorts
-- Grain: one row per (cohort_month, months_since_acquisition)
-- Purpose: Monthly cohort retention analysis — the key metric for subscription/repeat businesses.
--          Shows what % of customers from each acquisition cohort return each subsequent month.

WITH orders AS (
    SELECT
        customer_sk,
        order_date,
        DATE_TRUNC('month', order_date)  AS order_month,
        gross_order_value
    FROM {{ ref('fct_orders') }}
    WHERE is_delivered = TRUE
),

-- First order month = acquisition cohort
customer_cohorts AS (
    SELECT
        customer_sk,
        MIN(order_month)  AS cohort_month
    FROM orders
    GROUP BY customer_sk
),

-- All orders with cohort label
orders_with_cohort AS (
    SELECT
        o.customer_sk,
        c.cohort_month,
        o.order_month,
        DATEDIFF('month', c.cohort_month, o.order_month)  AS months_since_acquisition,
        o.gross_order_value
    FROM orders            AS o
    JOIN customer_cohorts  AS c ON o.customer_sk = c.customer_sk
),

-- Cohort size (denominator for retention %)
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_sk)  AS cohort_size
    FROM customer_cohorts
    GROUP BY cohort_month
),

-- Active customers per cohort per month
cohort_activity AS (
    SELECT
        cohort_month,
        months_since_acquisition,
        COUNT(DISTINCT customer_sk)  AS active_customers,
        SUM(gross_order_value)       AS cohort_revenue
    FROM orders_with_cohort
    GROUP BY 1, 2
)

SELECT
    ca.cohort_month,
    ca.months_since_acquisition,
    cs.cohort_size,
    ca.active_customers,
    ROUND(ca.active_customers::FLOAT / NULLIF(cs.cohort_size, 0) * 100, 1)  AS retention_rate_pct,
    ca.cohort_revenue,
    ROUND(ca.cohort_revenue / NULLIF(ca.active_customers, 0), 2)            AS avg_revenue_per_active

FROM cohort_activity    AS ca
JOIN cohort_sizes       AS cs ON ca.cohort_month = cs.cohort_month
ORDER BY ca.cohort_month, ca.months_since_acquisition
