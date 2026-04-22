-- int_clickstream__sessionized
-- Grain: one row per event_id
-- Purpose: Add session-level attributes to each clickstream event:
--   - sequential position within session
--   - whether the session ultimately converted (purchase)
--   - session start/end timestamps

WITH events AS (
    SELECT * FROM {{ ref('stg_clickstream__events') }}
),

session_outcomes AS (
    -- Determine which sessions resulted in a purchase
    SELECT
        session_id,
        MIN(event_timestamp)                                        AS session_start,
        MAX(event_timestamp)                                        AS session_end,
        COUNT(*)                                                    AS total_events,
        MAX(CASE WHEN event_type = 'purchase' THEN 1 ELSE 0 END)   AS is_converted,
        MAX(CASE WHEN event_type = 'add_to_cart' THEN 1 ELSE 0 END) AS has_cart_add,
        MAX(CASE WHEN event_type = 'checkout' THEN 1 ELSE 0 END)   AS has_checkout
    FROM events
    GROUP BY session_id
),

sessionized AS (
    SELECT
        e.event_id,
        e.session_id,
        e.customer_id,
        e.event_type,
        e.product_id,
        e.event_timestamp,
        e.event_date,
        e.event_hour,
        e.device_type,
        e.page_url,
        e.utm_source,
        e.utm_medium,
        e.utm_campaign,

        -- Session context
        so.session_start,
        so.session_end,
        so.total_events                  AS session_event_count,
        so.is_converted::BOOLEAN         AS is_converted_session,
        so.has_cart_add::BOOLEAN         AS session_had_cart_add,
        so.has_checkout::BOOLEAN         AS session_had_checkout,

        -- Position within session
        ROW_NUMBER() OVER (
            PARTITION BY e.session_id
            ORDER BY e.event_timestamp
        )                                AS session_sequence_number,

        -- Time since session start (seconds)
        DATEDIFF('second', so.session_start, e.event_timestamp) AS seconds_from_session_start

    FROM events       AS e
    LEFT JOIN session_outcomes AS so ON e.session_id = so.session_id
)

SELECT * FROM sessionized
