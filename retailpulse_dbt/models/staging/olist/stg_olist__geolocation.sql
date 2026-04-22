-- stg_olist__geolocation
-- Grain: one row per zip_code_prefix (deduplicated — source has ~1M rows with many dupes)
-- Strategy: take the average lat/lng per ZIP code as a representative centroid.

WITH source AS (
    SELECT * FROM {{ source('olist', 'geolocation_raw') }}
),

deduplicated AS (
    SELECT
        LPAD(geolocation_zip_code_prefix, 5, '0')    AS zip_code_prefix,
        AVG(geolocation_lat::FLOAT)                   AS latitude,
        AVG(geolocation_lng::FLOAT)                   AS longitude,
        -- Take the most common city name for this ZIP
        MODE(INITCAP(LOWER(TRIM(geolocation_city))))  AS city,
        MODE(UPPER(TRIM(geolocation_state)))          AS state
    FROM source
    WHERE geolocation_zip_code_prefix IS NOT NULL
      AND geolocation_lat::FLOAT BETWEEN -34.0 AND 5.5   -- Brazil lat bounds
      AND geolocation_lng::FLOAT BETWEEN -74.0 AND -34.0 -- Brazil lng bounds
    GROUP BY 1
)

SELECT * FROM deduplicated
