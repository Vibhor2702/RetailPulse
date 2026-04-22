{{
    config(
        materialized        = 'incremental',
        unique_key          = 'order_sk',
        incremental_strategy = 'merge',
        cluster_by          = ['order_date_sk', 'customer_sk'],
        incremental_predicates = [
            "DBT_INTERNAL_DEST.order_date >= dateadd(day, -3, current_date())"
        ],
        on_schema_change    = 'sync_all_columns',
        tags                = ['incremental', 'fact', 'core']
    )
}}

-- fct_orders
-- Grain: one row per order_id
-- Incremental: merge on order_sk; predicate limits scan to last 3 days
-- This is the central fact table — all revenue and order-level analysis starts here.

WITH orders AS (
    SELECT * FROM {{ ref('int_orders__enriched') }}
),

payments AS (
    SELECT * FROM {{ ref('int_payments__aggregated') }}
),

-- Order-level item aggregates (price and freight rolled up from items)
item_agg AS (
    SELECT
        order_id,
        COUNT(*)                AS order_item_count,
        SUM(item_price)         AS gross_item_revenue,
        SUM(item_freight_value) AS total_freight_value
    FROM {{ ref('stg_olist__order_items') }}
    GROUP BY order_id
),

customers AS (
    SELECT customer_sk, customer_unique_id FROM {{ ref('dim_customers') }}
),

sellers AS (
    SELECT seller_sk, seller_id FROM {{ ref('dim_sellers') }}
),

dates AS (
    SELECT date_sk, full_date FROM {{ ref('dim_dates') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['o.order_id']) }}              AS order_sk,

        -- Natural / degenerate keys
        o.order_id,
        o.customer_id,

        -- Foreign keys to dimensions
        c.customer_sk,
        s.seller_sk,
        d_order.date_sk                                           AS order_date_sk,
        d_est.date_sk                                             AS estimated_delivery_date_sk,
        d_del.date_sk                                             AS actual_delivery_date_sk,

        -- Order attributes
        o.order_status,
        o.is_delivered,
        o.is_canceled,

        -- Delivery metrics
        o.actual_delivery_days,
        o.estimated_delivery_days,
        o.is_late_delivery,

        -- Monetary measures
        COALESCE(ia.gross_item_revenue, 0)                        AS gross_order_value,
        COALESCE(ia.total_freight_value, 0)                       AS freight_value,
        COALESCE(p.total_payment_value, 0)                        AS total_payment_value,
        COALESCE(ia.order_item_count, 0)                          AS order_item_count,

        -- Payment attributes
        p.primary_payment_type,
        p.max_payment_installments                                AS payment_installments,

        -- Time dimensions (for easy filtering without joining dim_dates)
        o.order_date,
        o.order_month,
        o.order_year,

        -- Timestamps
        o.order_purchased_at,
        o.order_approved_at,
        o.order_shipped_at,
        o.order_delivered_at,
        o.order_estimated_delivery_at,

        -- Metadata
        CURRENT_TIMESTAMP()                                       AS dbt_updated_at

    FROM orders AS o
    LEFT JOIN item_agg  AS ia ON o.order_id           = ia.order_id
    LEFT JOIN payments  AS p  ON o.order_id           = p.order_id
    LEFT JOIN customers AS c  ON o.customer_unique_id  = c.customer_unique_id
    LEFT JOIN sellers   AS s  ON o.primary_seller_id   = s.seller_id
    LEFT JOIN dates     AS d_order ON o.order_date           = d_order.full_date
    LEFT JOIN dates     AS d_est   ON o.estimated_delivery_date = d_est.full_date
    LEFT JOIN dates     AS d_del   ON o.actual_delivery_date    = d_del.full_date
)

SELECT * FROM final

{% if is_incremental() %}
    -- Only process orders updated in the last 3 days (late arrivals + status updates)
    WHERE order_date >= DATEADD('day', -3, CURRENT_DATE())
       OR order_delivered_at >= DATEADD('day', -3, CURRENT_TIMESTAMP())
       OR order_purchased_at >= DATEADD('day', -3, CURRENT_TIMESTAMP())
{% endif %}
