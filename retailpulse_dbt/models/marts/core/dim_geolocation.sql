-- dim_geolocation
-- Grain: one row per zip_code_prefix
-- Materialization: table (full-refresh — ~18k rows after dedup)

WITH geo AS (
    SELECT * FROM {{ ref('stg_olist__geolocation') }}
),

states AS (
    SELECT state_abbr, state_name, region FROM {{ ref('brazil_states') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['g.zip_code_prefix']) }}    AS geo_sk,

        -- Natural key
        g.zip_code_prefix,

        -- Coordinates
        g.latitude,
        g.longitude,

        -- Location hierarchy
        g.city,
        g.state                                                AS state_abbr,
        COALESCE(s.state_name, g.state)                        AS state_name,
        COALESCE(s.region, 'Unknown')                          AS region,

        -- Metadata
        CURRENT_TIMESTAMP()                                    AS dbt_updated_at

    FROM geo AS g
    LEFT JOIN states AS s ON g.state = s.state_abbr
)

SELECT * FROM final
