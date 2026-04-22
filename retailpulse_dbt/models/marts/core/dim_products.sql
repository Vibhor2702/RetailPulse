-- dim_products
-- Grain: one row per product_id
-- Materialization: table (full-refresh — ~33k rows)

WITH products AS (
    SELECT * FROM {{ ref('stg_olist__products') }}
),

category_map AS (
    SELECT * FROM {{ ref('product_category_mapping') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['p.product_id']) }}         AS product_sk,

        -- Natural key
        p.product_id,

        -- Category (with PT→EN mapping from seed)
        p.product_category_name                                AS product_category_pt,
        COALESCE(c.category_name_en, 'Unknown')                AS product_category_en,
        COALESCE(c.department, 'Other')                        AS product_department,

        -- Physical attributes
        p.product_weight_g,
        p.product_length_cm,
        p.product_height_cm,
        p.product_width_cm,
        p.product_volume_cm3,

        -- Content attributes
        p.product_name_length,
        p.product_description_length,
        p.product_photos_qty,

        -- Completeness flags
        CASE WHEN p.product_category_name IS NOT NULL THEN TRUE ELSE FALSE END  AS has_category,
        CASE WHEN p.product_weight_g IS NOT NULL THEN TRUE ELSE FALSE END       AS has_dimensions,
        CASE WHEN p.product_photos_qty > 0 THEN TRUE ELSE FALSE END             AS has_photos,

        -- Metadata
        CURRENT_TIMESTAMP()                                    AS dbt_updated_at

    FROM products AS p
    LEFT JOIN category_map AS c ON p.product_category_name = c.category_name_pt
)

SELECT * FROM final
