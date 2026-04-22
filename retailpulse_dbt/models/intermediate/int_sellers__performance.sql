-- int_sellers__performance
-- Grain: one row per seller_id
-- Purpose: Aggregate seller KPIs for use in dim_sellers tier assignment.

WITH items AS (
    SELECT * FROM {{ ref('stg_olist__order_items') }}
),

orders AS (
    SELECT * FROM {{ ref('int_orders__enriched') }}
),

reviews AS (
    SELECT * FROM {{ ref('int_reviews__with_sentiment') }}
),

seller_orders AS (
    SELECT
        i.seller_id,
        o.order_id,
        o.order_date,
        o.is_delivered,
        o.is_canceled,
        o.is_late_delivery,
        i.item_price,
        i.item_freight_value,
        r.review_score,
        r.cortex_sentiment_score
    FROM items AS i
    LEFT JOIN orders  AS o  ON i.order_id  = o.order_id
    LEFT JOIN reviews AS r  ON i.order_id  = r.order_id
),

aggregated AS (
    SELECT
        seller_id,
        COUNT(DISTINCT order_id)                                       AS total_orders,
        COUNT(DISTINCT CASE WHEN is_delivered THEN order_id END)       AS delivered_orders,
        COUNT(DISTINCT CASE WHEN is_canceled  THEN order_id END)       AS canceled_orders,
        COUNT(DISTINCT CASE WHEN is_late_delivery THEN order_id END)   AS late_orders,
        ROUND(SUM(item_price), 2)                                      AS total_gmv,
        ROUND(AVG(item_price), 2)                                      AS avg_item_price,
        ROUND(AVG(review_score), 2)                                    AS avg_review_score,
        ROUND(AVG(cortex_sentiment_score), 3)                          AS avg_sentiment_score,
        {{ safe_divide('COUNT(DISTINCT CASE WHEN is_late_delivery THEN order_id END)',
                       'NULLIF(COUNT(DISTINCT CASE WHEN is_delivered THEN order_id END), 0)') }}
                                                                       AS late_delivery_rate,
        MIN(order_date)                                                AS first_sale_date,
        MAX(order_date)                                                AS last_sale_date
    FROM seller_orders
    GROUP BY seller_id
),

tiered AS (
    SELECT
        *,
        CASE
            WHEN total_gmv >= 50000   THEN 'Gold'
            WHEN total_gmv >= 10000   THEN 'Silver'
            ELSE                           'Bronze'
        END AS seller_tier
    FROM aggregated
)

SELECT * FROM tiered
