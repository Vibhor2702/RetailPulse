-- mkt_funnel_conversion
-- Grain: one row per (event_date, device_type, utm_source)
-- Purpose: Daily funnel conversion rates from clickstream — how many sessions
--          progress from page_view → add_to_cart → checkout → purchase.

SELECT
    event_date,
    device_type,
    COALESCE(utm_source, 'direct')                                     AS utm_source,
    COALESCE(utm_medium, 'organic')                                    AS utm_medium,

    -- Session-level funnel counts
    COUNT(DISTINCT session_id)                                         AS total_sessions,
    COUNT(DISTINCT CASE WHEN session_had_cart_add  THEN session_id END) AS sessions_with_cart,
    COUNT(DISTINCT CASE WHEN session_had_checkout  THEN session_id END) AS sessions_with_checkout,
    COUNT(DISTINCT CASE WHEN is_converted_session  THEN session_id END) AS converted_sessions,

    -- Funnel conversion rates
    {{ safe_divide(
        "COUNT(DISTINCT CASE WHEN session_had_cart_add THEN session_id END)",
        "NULLIF(COUNT(DISTINCT session_id), 0)"
    ) }} * 100                                                         AS cart_rate_pct,

    {{ safe_divide(
        "COUNT(DISTINCT CASE WHEN session_had_checkout THEN session_id END)",
        "NULLIF(COUNT(DISTINCT CASE WHEN session_had_cart_add THEN session_id END), 0)"
    ) }} * 100                                                         AS checkout_rate_pct,

    {{ safe_divide(
        "COUNT(DISTINCT CASE WHEN is_converted_session THEN session_id END)",
        "NULLIF(COUNT(DISTINCT session_id), 0)"
    ) }} * 100                                                         AS overall_conversion_pct,

    -- Unique users
    COUNT(DISTINCT customer_sk)                                        AS logged_in_users

FROM {{ ref('fct_clickstream') }}
GROUP BY 1, 2, 3, 4
ORDER BY event_date DESC, total_sessions DESC
