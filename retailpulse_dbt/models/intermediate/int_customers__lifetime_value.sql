-- int_customers__lifetime_value
-- Grain: one row per customer_unique_id
-- Purpose: Customer-level CLV and RFM signals for dim_customers enrichment.

WITH orders AS (
    SELECT * FROM {{ ref('int_orders__enriched') }}
),

payments AS (
    SELECT * FROM {{ ref('int_payments__aggregated') }}
),

reviews AS (
    SELECT * FROM {{ ref('int_reviews__with_sentiment') }}
),

customer_orders AS (
    SELECT
        o.customer_unique_id,
        o.order_id,
        o.order_date,
        o.is_delivered,
        o.is_canceled,
        o.is_late_delivery,
        p.total_payment_value,
        r.review_score
    FROM orders   AS o
    LEFT JOIN payments AS p ON o.order_id = p.order_id
    LEFT JOIN reviews  AS r ON o.order_id = r.order_id
),

aggregated AS (
    SELECT
        customer_unique_id,

        -- Recency, Frequency, Monetary (RFM base signals)
        DATEDIFF('day', MAX(order_date), CURRENT_DATE())         AS days_since_last_order,
        COUNT(DISTINCT order_id)                                  AS total_orders,
        ROUND(SUM(ZEROIFNULL(total_payment_value)), 2)           AS total_lifetime_revenue,
        ROUND(AVG(ZEROIFNULL(total_payment_value)), 2)           AS avg_order_value,

        -- Delivery experience
        COUNT(DISTINCT CASE WHEN is_late_delivery THEN order_id END) AS late_deliveries,
        {{ safe_divide(
            'COUNT(DISTINCT CASE WHEN is_late_delivery THEN order_id END)',
            'NULLIF(COUNT(DISTINCT CASE WHEN is_delivered THEN order_id END), 0)'
        ) }}                                                      AS late_delivery_rate,

        -- Satisfaction signals
        ROUND(AVG(review_score), 2)                              AS avg_review_score,

        -- Dates
        MIN(order_date)                                           AS first_order_date,
        MAX(order_date)                                           AS most_recent_order_date,

        -- Activity flag
        DATEDIFF('day', MAX(order_date), CURRENT_DATE()) <= 180  AS is_active

    FROM customer_orders
    GROUP BY customer_unique_id
),

-- RFM segmentation using NTILE (simplified — production would use more granular scoring)
rfm_scored AS (
    SELECT
        *,
        NTILE(4) OVER (ORDER BY days_since_last_order ASC)   AS r_score,  -- lower = better
        NTILE(4) OVER (ORDER BY total_orders DESC)            AS f_score,
        NTILE(4) OVER (ORDER BY total_lifetime_revenue DESC)  AS m_score
    FROM aggregated
),

segmented AS (
    SELECT
        *,
        r_score + f_score + m_score                           AS rfm_total,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3                   THEN 'Loyal Customers'
            WHEN r_score >= 4                                     THEN 'Recent Customers'
            WHEN f_score >= 4 AND m_score >= 4                   THEN 'Promising'
            WHEN r_score <= 2 AND f_score >= 3                   THEN 'At Risk'
            WHEN r_score <= 1                                     THEN 'Lost'
            ELSE                                                       'Needs Attention'
        END                                                    AS customer_segment
    FROM rfm_scored
)

SELECT * FROM segmented
