-- stg_olist__order_reviews
-- Grain: one row per review_id
-- Note: Some orders have multiple reviews. Dedup happens in intermediate layer.

WITH source AS (
    SELECT * FROM {{ source('olist', 'order_reviews_raw') }}
),

renamed AS (
    SELECT
        review_id,
        order_id,
        review_score::INT                                   AS review_score,
        NULLIF(TRIM(review_comment_title), '')              AS review_comment_title,
        NULLIF(TRIM(review_comment_message), '')            AS review_comment_message,
        LENGTH(COALESCE(review_comment_message, ''))        AS review_comment_length,
        TRY_TO_TIMESTAMP_TZ(review_creation_date)           AS review_created_at,
        TRY_TO_TIMESTAMP_TZ(review_answer_timestamp)        AS review_answered_at,

        -- Flags
        CASE
            WHEN review_comment_message IS NOT NULL
             AND LENGTH(TRIM(review_comment_message)) > 10
            THEN TRUE
            ELSE FALSE
        END                                                  AS has_comment,

        CASE
            WHEN review_score::INT <= 2 THEN 'negative'
            WHEN review_score::INT = 3  THEN 'neutral'
            WHEN review_score::INT >= 4 THEN 'positive'
        END                                                  AS sentiment_tier,

        _loaded_at
    FROM source
    WHERE review_id IS NOT NULL
      AND order_id IS NOT NULL
)

SELECT * FROM renamed
