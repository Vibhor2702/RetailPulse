{{
    config(
        materialized        = 'incremental',
        unique_key          = 'event_sk',
        incremental_strategy = 'merge',
        cluster_by          = ['event_date_sk', 'event_type'],
        incremental_predicates = [
            "DBT_INTERNAL_DEST.event_date >= dateadd(day, -1, current_date())"
        ],
        on_schema_change    = 'sync_all_columns',
        tags                = ['incremental', 'fact', 'core', 'streaming']
    )
}}

-- fct_clickstream
-- Grain: one row per event_id (high-volume streaming events)
-- Incremental: tighter 1-day predicate (streaming data is near-real-time, no late arrivals)

WITH events AS (
    SELECT * FROM {{ ref('int_clickstream__sessionized') }}
),

customers AS (
    SELECT customer_sk, customer_unique_id FROM {{ ref('dim_customers') }}
),

products AS (
    SELECT product_sk, product_id FROM {{ ref('dim_products') }}
),

dates AS (
    SELECT date_sk, full_date FROM {{ ref('dim_dates') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['e.event_id']) }}            AS event_sk,

        -- Natural key
        e.event_id,
        e.session_id,

        -- Foreign keys (nullable — anonymous sessions don't have customer_sk)
        c.customer_sk,
        p.product_sk,
        d.date_sk                                               AS event_date_sk,

        -- Event classification
        e.event_type,
        e.device_type,

        -- URLs and attribution
        e.page_url,
        e.utm_source,
        e.utm_medium,
        e.utm_campaign,

        -- Session context
        e.session_start,
        e.session_end,
        e.session_event_count,
        e.is_converted_session,
        e.session_had_cart_add,
        e.session_had_checkout,
        e.session_sequence_number,
        e.seconds_from_session_start,

        -- Time
        e.event_timestamp,
        e.event_date,
        e.event_hour,

        -- Metadata
        CURRENT_TIMESTAMP()                                     AS dbt_updated_at

    FROM events     AS e
    LEFT JOIN customers AS c ON e.customer_id = c.customer_unique_id
    LEFT JOIN products  AS p ON e.product_id  = p.product_id
    LEFT JOIN dates     AS d ON e.event_date   = d.full_date
)

SELECT * FROM final

{% if is_incremental() %}
    WHERE event_date >= DATEADD('day', -1, CURRENT_DATE())
{% endif %}
