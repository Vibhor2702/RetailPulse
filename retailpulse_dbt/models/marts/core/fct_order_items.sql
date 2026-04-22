{{
    config(
        materialized        = 'incremental',
        unique_key          = 'order_item_sk',
        incremental_strategy = 'merge',
        cluster_by          = ['order_date_sk', 'product_sk'],
        incremental_predicates = [
            "DBT_INTERNAL_DEST.order_date >= dateadd(day, -3, current_date())"
        ],
        on_schema_change    = 'sync_all_columns',
        tags                = ['incremental', 'fact', 'core']
    )
}}

-- fct_order_items
-- Grain: one row per (order_id, order_item_id)
-- Incremental: merge on order_item_sk

WITH items AS (
    SELECT * FROM {{ ref('int_order_items__with_product') }}
),

orders AS (
    SELECT order_id, order_date, customer_unique_id, order_purchased_at
    FROM {{ ref('int_orders__enriched') }}
),

products AS (
    SELECT product_sk, product_id FROM {{ ref('dim_products') }}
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
        {{ generate_surrogate_key(['i.order_id', 'i.order_item_id']) }}  AS order_item_sk,

        -- Natural keys
        i.order_id,
        i.order_item_id,

        -- Foreign keys
        p.product_sk,
        s.seller_sk,
        d.date_sk                                              AS order_date_sk,

        -- Measures
        i.item_price,
        i.item_freight_value,
        i.item_total_value,

        -- Product context (denormalized for query convenience)
        i.product_category_name,
        i.product_category_name_en,
        i.product_department,
        i.product_weight_g,

        -- Shipping
        i.shipping_limit_at,

        -- Time dimension
        o.order_date,
        o.order_purchased_at,

        -- Metadata
        CURRENT_TIMESTAMP()                                    AS dbt_updated_at

    FROM items     AS i
    LEFT JOIN orders   AS o  ON i.order_id   = o.order_id
    LEFT JOIN products AS p  ON i.product_id  = p.product_id
    LEFT JOIN sellers  AS s  ON i.seller_id   = s.seller_id
    LEFT JOIN dates    AS d  ON o.order_date  = d.full_date
)

SELECT * FROM final

{% if is_incremental() %}
    WHERE order_date >= DATEADD('day', -3, CURRENT_DATE())
{% endif %}
