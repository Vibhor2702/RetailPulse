-- int_order_items__with_product
-- Grain: one row per (order_id, order_item_id)
-- Purpose: Join order items with product category mapping for mart enrichment.

WITH items AS (
    SELECT * FROM {{ ref('stg_olist__order_items') }}
),

products AS (
    SELECT * FROM {{ ref('stg_olist__products') }}
),

category_map AS (
    SELECT * FROM {{ ref('product_category_mapping') }}
),

enriched AS (
    SELECT
        i.order_id,
        i.order_item_id,
        i.product_id,
        i.seller_id,
        i.shipping_limit_at,
        i.item_price,
        i.item_freight_value,
        i.item_total_value,

        -- Product attributes
        p.product_category_name,
        COALESCE(c.category_name_en, 'Unknown')  AS product_category_name_en,
        COALESCE(c.department, 'Other')           AS product_department,
        p.product_weight_g,
        p.product_volume_cm3,
        p.product_photos_qty

    FROM items     AS i
    LEFT JOIN products     AS p ON i.product_id = p.product_id
    LEFT JOIN category_map AS c ON p.product_category_name = c.category_name_pt
)

SELECT * FROM enriched
