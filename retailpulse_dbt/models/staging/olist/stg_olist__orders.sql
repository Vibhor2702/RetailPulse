-- stg_olist__orders
-- Grain: one row per order_id
-- Purpose: Rename columns, cast types, add clean boolean flags.
--          No business logic — pure staging layer.

WITH source AS (
    SELECT * FROM {{ source('olist', 'orders_raw') }}
),

renamed AS (
    SELECT
        -- Keys
        order_id,
        customer_id,

        -- Status
        LOWER(TRIM(order_status))                                           AS order_status,

        -- Timestamps: cast VARCHAR → TIMESTAMP_TZ
        TRY_TO_TIMESTAMP_TZ(order_purchase_timestamp)                       AS order_purchased_at,
        TRY_TO_TIMESTAMP_TZ(order_approved_at)                              AS order_approved_at,
        TRY_TO_TIMESTAMP_TZ(order_delivered_carrier_date)                   AS order_shipped_at,
        TRY_TO_TIMESTAMP_TZ(order_delivered_customer_date)                  AS order_delivered_at,
        TRY_TO_TIMESTAMP_TZ(order_estimated_delivery_date)                  AS order_estimated_delivery_at,

        -- Derived flags
        CASE
            WHEN LOWER(TRIM(order_status)) = 'delivered' THEN TRUE
            ELSE FALSE
        END                                                                  AS is_delivered,

        CASE
            WHEN LOWER(TRIM(order_status)) IN ('canceled', 'unavailable') THEN TRUE
            ELSE FALSE
        END                                                                  AS is_canceled,

        -- Metadata
        _loaded_at

    FROM source
)

SELECT * FROM renamed
