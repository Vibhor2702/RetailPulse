-- stg_olist__customers
-- Grain: one row per customer_id (order-scoped)
-- Note: customer_unique_id is the true customer deduplication key.
--       Use customer_unique_id for customer-level analytics.

WITH source AS (
    SELECT * FROM {{ source('olist', 'customers_raw') }}
),

renamed AS (
    SELECT
        customer_id,
        customer_unique_id,
        LPAD(customer_zip_code_prefix, 5, '0')              AS customer_zip_code_prefix,
        INITCAP(LOWER(TRIM(customer_city)))                  AS customer_city,
        UPPER(TRIM(customer_state))                          AS customer_state,
        _loaded_at
    FROM source
)

SELECT * FROM renamed
