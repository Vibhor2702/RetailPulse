-- stg_olist__sellers
-- Grain: one row per seller_id

WITH source AS (
    SELECT * FROM {{ source('olist', 'sellers_raw') }}
),

renamed AS (
    SELECT
        seller_id,
        LPAD(seller_zip_code_prefix, 5, '0')         AS seller_zip_code_prefix,
        INITCAP(LOWER(TRIM(seller_city)))             AS seller_city,
        UPPER(TRIM(seller_state))                     AS seller_state,
        _loaded_at
    FROM source
)

SELECT * FROM renamed
