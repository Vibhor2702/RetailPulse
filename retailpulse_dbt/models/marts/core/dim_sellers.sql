-- dim_sellers
-- Grain: one row per seller_id
-- Materialization: table (full-refresh — ~3k rows)
-- SCD2 history is available in SNAPSHOTS.SCD_SELLERS for point-in-time queries.

WITH sellers AS (
    SELECT * FROM {{ ref('stg_olist__sellers') }}
),

perf AS (
    SELECT * FROM {{ ref('int_sellers__performance') }}
),

states AS (
    SELECT state_abbr, state_name, region FROM {{ ref('brazil_states') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['s.seller_id']) }}           AS seller_sk,

        -- Natural key
        s.seller_id,

        -- Location
        s.seller_city,
        s.seller_state,
        COALESCE(st.state_name, s.seller_state)                AS seller_state_name,
        COALESCE(st.region, 'Unknown')                         AS seller_region,
        s.seller_zip_code_prefix,

        -- Performance tier (Gold / Silver / Bronze)
        COALESCE(perf.seller_tier, 'Bronze')                   AS seller_tier,
        COALESCE(perf.total_orders, 0)                         AS total_orders,
        COALESCE(perf.total_gmv, 0)                            AS total_gmv,
        COALESCE(perf.avg_review_score, NULL)                  AS avg_review_score,
        COALESCE(perf.avg_sentiment_score, NULL)               AS avg_sentiment_score,
        COALESCE(perf.late_delivery_rate, 0)                   AS late_delivery_rate,

        -- Dates
        perf.first_sale_date,
        perf.last_sale_date,

        -- Activity flag
        CASE
            WHEN perf.last_sale_date >= DATEADD('day', -180, CURRENT_DATE()) THEN TRUE
            ELSE FALSE
        END                                                     AS is_active,

        -- Metadata
        CURRENT_TIMESTAMP()                                     AS dbt_updated_at

    FROM sellers AS s
    LEFT JOIN perf   ON s.seller_id   = perf.seller_id
    LEFT JOIN states AS st ON s.seller_state = st.state_abbr
)

SELECT * FROM final
