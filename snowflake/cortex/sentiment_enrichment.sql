-- =============================================================================
-- RetailPulse Analytics Platform — Cortex Sentiment Enrichment
-- Run as: RETAILPULSE_ENGINEER (warehouse: WH_CORTEX)
-- Description: Uses SNOWFLAKE.CORTEX.SENTIMENT() to score customer review
--   comments. Scores range from -1 (very negative) to +1 (very positive).
--   This logic is also embedded in dbt model: int_reviews__with_sentiment.sql
--   Run this script standalone to backfill or test Cortex availability.
-- =============================================================================

USE ROLE RETAILPULSE_ENGINEER;
USE WAREHOUSE WH_CORTEX;
USE DATABASE RETAILPULSE_RAW;

-- ---------------------------------------------------------------------------
-- Test Cortex availability (should return a score between -1 and 1)
-- ---------------------------------------------------------------------------

SELECT SNOWFLAKE.CORTEX.SENTIMENT('The product was amazing, delivery was fast!') AS test_score;

-- ---------------------------------------------------------------------------
-- Sample: Sentiment scoring on a batch of reviews
-- ---------------------------------------------------------------------------

SELECT
    r.review_id,
    r.order_id,
    r.review_score,
    r.review_comment_message,

    -- Core sentiment score: -1 to +1
    SNOWFLAKE.CORTEX.SENTIMENT(r.review_comment_message)           AS cortex_sentiment_score,

    -- Categorical label derived from score thresholds
    CASE
        WHEN SNOWFLAKE.CORTEX.SENTIMENT(r.review_comment_message) >  0.3  THEN 'POSITIVE'
        WHEN SNOWFLAKE.CORTEX.SENTIMENT(r.review_comment_message) < -0.3  THEN 'NEGATIVE'
        ELSE 'NEUTRAL'
    END                                                              AS cortex_sentiment_label,

    -- Validation: compare model score vs human star rating
    CASE
        WHEN review_score >= 4 AND SNOWFLAKE.CORTEX.SENTIMENT(r.review_comment_message) >  0.3 THEN 'ALIGNED'
        WHEN review_score <= 2 AND SNOWFLAKE.CORTEX.SENTIMENT(r.review_comment_message) < -0.3 THEN 'ALIGNED'
        WHEN review_score = 3                                                                    THEN 'NEUTRAL_SKIP'
        ELSE 'MISALIGNED'
    END                                                              AS alignment_check

FROM RETAILPULSE_RAW.OLIST.ORDER_REVIEWS_RAW AS r
WHERE r.review_comment_message IS NOT NULL
  AND LENGTH(TRIM(r.review_comment_message)) > 10  -- skip trivially short comments
LIMIT 100;

-- ---------------------------------------------------------------------------
-- Aggregate: Sentiment distribution vs star ratings
-- ---------------------------------------------------------------------------

WITH sentiment_scored AS (
    SELECT
        review_score::INT AS review_score,
        SNOWFLAKE.CORTEX.SENTIMENT(review_comment_message) AS sentiment_score
    FROM RETAILPULSE_RAW.OLIST.ORDER_REVIEWS_RAW
    WHERE review_comment_message IS NOT NULL
      AND LENGTH(TRIM(review_comment_message)) > 10
    LIMIT 5000  -- limit for cost control in exploratory run
)
SELECT
    review_score,
    COUNT(*)                    AS review_count,
    ROUND(AVG(sentiment_score), 3) AS avg_sentiment,
    ROUND(MIN(sentiment_score), 3) AS min_sentiment,
    ROUND(MAX(sentiment_score), 3) AS max_sentiment,
    COUNT(CASE WHEN sentiment_score >  0.3 THEN 1 END) AS positive_count,
    COUNT(CASE WHEN sentiment_score < -0.3 THEN 1 END) AS negative_count
FROM sentiment_scored
GROUP BY 1
ORDER BY 1 DESC;
