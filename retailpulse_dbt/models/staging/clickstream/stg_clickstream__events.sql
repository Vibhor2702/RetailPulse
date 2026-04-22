-- stg_clickstream__events
-- Grain: one row per event_id
-- Source: RETAILPULSE_RAW.CLICKSTREAM.EVENTS_PROCESSED (written by Snowflake Task)
-- Purpose: Clean typing and light standardization on streaming events.

WITH source AS (
    SELECT * FROM {{ source('clickstream', 'events_processed') }}
),

renamed AS (
    SELECT
        event_id,
        session_id,
        customer_id,
        event_type,
        product_id,
        event_timestamp,
        TO_DATE(event_timestamp)                    AS event_date,
        DATE_PART('hour', event_timestamp)::INT     AS event_hour,
        LOWER(TRIM(device_type))                    AS device_type,
        page_url,
        referrer_url,
        utm_source,
        utm_medium,
        utm_campaign,
        raw_payload,
        _ingested_at,
        _processed_at
    FROM source
    WHERE event_id IS NOT NULL
      AND event_timestamp IS NOT NULL
)

SELECT * FROM renamed
