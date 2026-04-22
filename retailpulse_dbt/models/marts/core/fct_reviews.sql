{{
    config(
        materialized        = 'incremental',
        unique_key          = 'review_sk',
        incremental_strategy = 'merge',
        cluster_by          = ['review_date_sk'],
        incremental_predicates = [
            "DBT_INTERNAL_DEST.review_date >= dateadd(day, -3, current_date())"
        ],
        on_schema_change    = 'sync_all_columns',
        tags                = ['incremental', 'fact', 'core']
    )
}}

-- fct_reviews
-- Grain: one row per order (latest review per order — deduped in int_reviews)
-- Key differentiator: cortex_sentiment_score from Snowflake Cortex AI

WITH reviews AS (
    SELECT * FROM {{ ref('int_reviews__with_sentiment') }}
),

orders AS (
    SELECT order_id, customer_unique_id, order_date FROM {{ ref('int_orders__enriched') }}
),

customers AS (
    SELECT customer_sk, customer_unique_id FROM {{ ref('dim_customers') }}
),

dates AS (
    SELECT date_sk, full_date FROM {{ ref('dim_dates') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['r.review_id']) }}           AS review_sk,

        -- Natural keys
        r.review_id,
        r.order_id,

        -- Foreign keys
        c.customer_sk,
        d.date_sk                                               AS review_date_sk,

        -- Review content
        r.review_score,
        r.review_comment_title,
        r.review_comment_message,
        r.review_comment_length,
        r.has_comment,
        r.sentiment_tier,                                       -- rule-based tier

        -- Cortex AI sentiment (the differentiator)
        r.cortex_sentiment_score,
        r.cortex_sentiment_label,

        -- Timestamps
        r.review_created_at,
        r.review_answered_at,
        o.order_date,

        -- Date key
        TO_DATE(r.review_created_at)                            AS review_date,

        -- Metadata
        CURRENT_TIMESTAMP()                                     AS dbt_updated_at

    FROM reviews   AS r
    LEFT JOIN orders    AS o ON r.order_id           = o.order_id
    LEFT JOIN customers AS c ON o.customer_unique_id  = c.customer_unique_id
    LEFT JOIN dates     AS d ON TO_DATE(r.review_created_at) = d.full_date
)

SELECT * FROM final

{% if is_incremental() %}
    WHERE review_date >= DATEADD('day', -3, CURRENT_DATE())
{% endif %}
