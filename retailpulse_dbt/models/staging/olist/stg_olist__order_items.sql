-- stg_olist__order_items
-- Grain: one row per (order_id, order_item_id)

WITH source AS (
    SELECT * FROM {{ source('olist', 'order_items_raw') }}
),

renamed AS (
    SELECT
        order_id,
        order_item_id::INT                               AS order_item_id,
        product_id,
        seller_id,
        TRY_TO_TIMESTAMP_TZ(shipping_limit_date)         AS shipping_limit_at,
        TRY_TO_DECIMAL(price, 10, 2)                     AS item_price,
        TRY_TO_DECIMAL(freight_value, 10, 2)             AS item_freight_value,
        TRY_TO_DECIMAL(price, 10, 2)
            + TRY_TO_DECIMAL(freight_value, 10, 2)       AS item_total_value,
        _loaded_at
    FROM source
    WHERE order_id IS NOT NULL
      AND order_item_id IS NOT NULL
)

SELECT * FROM renamed
