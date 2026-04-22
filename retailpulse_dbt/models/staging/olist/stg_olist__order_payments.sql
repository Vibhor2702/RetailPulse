-- stg_olist__order_payments
-- Grain: one row per (order_id, payment_sequential)

WITH source AS (
    SELECT * FROM {{ source('olist', 'order_payments_raw') }}
),

renamed AS (
    SELECT
        order_id,
        payment_sequential::INT                    AS payment_sequential,
        LOWER(TRIM(payment_type))                  AS payment_type,
        payment_installments::INT                  AS payment_installments,
        TRY_TO_DECIMAL(payment_value, 10, 2)       AS payment_value,
        _loaded_at
    FROM source
    WHERE order_id IS NOT NULL
)

SELECT * FROM renamed
