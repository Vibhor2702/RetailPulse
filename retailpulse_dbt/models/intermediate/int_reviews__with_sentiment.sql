-- int_reviews__with_sentiment
-- Grain: one row per order_id (latest review per order after deduplication)
-- Purpose: Enrich reviews with Snowflake Cortex sentiment scores.
--          Deduplicates orders with multiple reviews (keep most recent).

WITH reviews AS (
    SELECT * FROM {{ ref('stg_olist__order_reviews') }}
),

-- Deduplicate: some orders have multiple reviews — keep the most recent
deduped AS (
    SELECT
        review_id,
        order_id,
        review_score,
        review_comment_title,
        review_comment_message,
        review_comment_length,
        review_created_at,
        review_answered_at,
        has_comment,
        sentiment_tier,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY review_created_at DESC, review_id
        ) AS rn
    FROM reviews
),

latest_per_order AS (
    SELECT * FROM deduped WHERE rn = 1
),

-- Apply Cortex sentiment scoring where comment text is available
with_sentiment AS (
    SELECT
        review_id,
        order_id,
        review_score,
        review_comment_title,
        review_comment_message,
        review_comment_length,
        review_created_at,
        review_answered_at,
        has_comment,
        sentiment_tier,

        -- Cortex sentiment: -1 (very negative) to +1 (very positive)
        -- Only scored when a meaningful comment is present
        CASE
            WHEN has_comment THEN
                SNOWFLAKE.CORTEX.SENTIMENT(review_comment_message)
            ELSE NULL
        END                                              AS cortex_sentiment_score,

        CASE
            WHEN has_comment THEN
                CASE
                    WHEN SNOWFLAKE.CORTEX.SENTIMENT(review_comment_message) >  0.3 THEN 'POSITIVE'
                    WHEN SNOWFLAKE.CORTEX.SENTIMENT(review_comment_message) < -0.3 THEN 'NEGATIVE'
                    ELSE 'NEUTRAL'
                END
            ELSE NULL
        END                                              AS cortex_sentiment_label

    FROM latest_per_order
)

SELECT * FROM with_sentiment
