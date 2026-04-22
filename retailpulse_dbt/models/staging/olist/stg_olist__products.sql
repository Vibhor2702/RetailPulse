-- stg_olist__products
-- Grain: one row per product_id
-- Note: Source columns have intentional typos (lenght vs length) — preserved in raw,
--       corrected here in staging.

WITH source AS (
    SELECT * FROM {{ source('olist', 'products_raw') }}
),

renamed AS (
    SELECT
        product_id,
        LOWER(TRIM(product_category_name))              AS product_category_name,
        product_name_lenght::INT                        AS product_name_length,        -- typo corrected
        product_description_lenght::INT                 AS product_description_length, -- typo corrected
        product_photos_qty::INT                         AS product_photos_qty,
        product_weight_g::FLOAT                         AS product_weight_g,
        product_length_cm::FLOAT                        AS product_length_cm,
        product_height_cm::FLOAT                        AS product_height_cm,
        product_width_cm::FLOAT                         AS product_width_cm,

        -- Derived: dimensional volume in cubic centimeters
        ZEROIFNULL(product_length_cm::FLOAT)
            * ZEROIFNULL(product_height_cm::FLOAT)
            * ZEROIFNULL(product_width_cm::FLOAT)       AS product_volume_cm3,

        _loaded_at
    FROM source
)

SELECT * FROM renamed
