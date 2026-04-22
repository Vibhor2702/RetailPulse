-- int_orders__enriched
-- Grain: one row per order_id
-- Purpose: Central enrichment model joining orders with customer and seller context.
--          Ephemeral — composes into fct_orders and other mart models.

WITH orders AS (
    SELECT * FROM {{ ref('stg_olist__orders') }}
),

customers AS (
    SELECT * FROM {{ ref('stg_olist__customers') }}
),

-- Aggregate items to get primary seller per order (seller with highest item count)
order_seller AS (
    SELECT
        order_id,
        seller_id,
        COUNT(*)        AS item_count,
        SUM(item_price) AS item_revenue,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY COUNT(*) DESC, SUM(item_price) DESC
        )               AS seller_rank
    FROM {{ ref('stg_olist__order_items') }}
    GROUP BY 1, 2
),

primary_seller AS (
    SELECT order_id, seller_id AS primary_seller_id
    FROM order_seller
    WHERE seller_rank = 1
),

enriched AS (
    SELECT
        -- Order keys
        o.order_id,
        o.customer_id,
        c.customer_unique_id,
        ps.primary_seller_id,

        -- Order attributes
        o.order_status,
        o.is_delivered,
        o.is_canceled,

        -- Timestamps
        o.order_purchased_at,
        o.order_approved_at,
        o.order_shipped_at,
        o.order_delivered_at,
        o.order_estimated_delivery_at,

        -- Date keys (for dim_dates joins)
        TO_DATE(o.order_purchased_at)            AS order_date,
        TO_DATE(o.order_estimated_delivery_at)   AS estimated_delivery_date,
        TO_DATE(o.order_delivered_at)            AS actual_delivery_date,

        -- Delivery performance
        DATEDIFF('day', o.order_purchased_at, o.order_delivered_at)           AS actual_delivery_days,
        DATEDIFF('day', o.order_purchased_at, o.order_estimated_delivery_at)  AS estimated_delivery_days,
        CASE
            WHEN o.is_delivered
             AND o.order_delivered_at > o.order_estimated_delivery_at
            THEN TRUE
            ELSE FALSE
        END                                                                    AS is_late_delivery,

        -- Time-based features for cohort analysis
        DATE_TRUNC('month', o.order_purchased_at)   AS order_month,
        DATE_TRUNC('year', o.order_purchased_at)    AS order_year,

        -- Customer location
        c.customer_city,
        c.customer_state,
        c.customer_zip_code_prefix

    FROM orders AS o
    LEFT JOIN customers   AS c  ON o.customer_id = c.customer_id
    LEFT JOIN primary_seller AS ps ON o.order_id = ps.order_id
)

SELECT * FROM enriched
