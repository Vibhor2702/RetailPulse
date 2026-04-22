-- =============================================================================
-- RetailPulse Analytics Platform — Cortex Product Classification
-- Run as: RETAILPULSE_ENGINEER (warehouse: WH_CORTEX)
-- Description: Uses SNOWFLAKE.CORTEX.COMPLETE() to assign refined English
--   department labels to products using the Portuguese category name + product
--   description length as context. This enriches dim_products with AI-derived
--   categories beyond the seed-based PT→EN translation.
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE WAREHOUSE WH_CORTEX;

-- ---------------------------------------------------------------------------
-- Test: Single product classification
-- ---------------------------------------------------------------------------

SELECT
    SNOWFLAKE.CORTEX.COMPLETE(
        'mistral-7b',
        CONCAT(
            'You are a product taxonomy expert for an e-commerce platform. ',
            'Given a product category name in Portuguese, return ONLY a single ',
            'English department label from this list: Electronics, Fashion, ',
            'Home & Garden, Sports & Outdoors, Health & Beauty, Books & Media, ',
            'Toys & Games, Food & Grocery, Automotive, Office & Stationery, ',
            'Pets, Baby & Kids, Other. ',
            'Category: "cama_mesa_banho". Department:'
        )
    ) AS classified_department;

-- ---------------------------------------------------------------------------
-- Batch classification: top product categories
-- ---------------------------------------------------------------------------

WITH distinct_categories AS (
    SELECT DISTINCT
        product_category_name,
        COUNT(*) OVER (PARTITION BY product_category_name) AS product_count
    FROM RETAILPULSE_RAW.OLIST.PRODUCTS_RAW
    WHERE product_category_name IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY product_category_name ORDER BY 1) = 1
    ORDER BY product_count DESC
    LIMIT 50  -- classify top 50 categories; seed handles the long tail
)
SELECT
    product_category_name,
    product_count,
    TRIM(
        SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-7b',
            CONCAT(
                'You are a product taxonomy expert. Return ONLY ONE English department label ',
                'from: Electronics, Fashion, Home & Garden, Sports & Outdoors, Health & Beauty, ',
                'Books & Media, Toys & Games, Food & Grocery, Automotive, Office & Stationery, ',
                'Pets, Baby & Kids, Other. ',
                'Portuguese category: "', product_category_name, '". Department:'
            )
        )
    )                          AS cortex_department_label
FROM distinct_categories
ORDER BY product_count DESC;

-- ---------------------------------------------------------------------------
-- Store results in a reference table (consumed by dbt int_products__classified)
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS RETAILPULSE_RAW.OLIST.PRODUCT_CATEGORY_AI_LABELS (
    product_category_name  VARCHAR(200) NOT NULL,
    cortex_department_label VARCHAR(100),
    classified_at          TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

-- Run the INSERT after reviewing the SELECT output above:
-- INSERT INTO RETAILPULSE_RAW.OLIST.PRODUCT_CATEGORY_AI_LABELS
--     (product_category_name, cortex_department_label)
-- SELECT
--     product_category_name,
--     TRIM(SNOWFLAKE.CORTEX.COMPLETE('mistral-7b', ...))
-- FROM distinct_categories;
