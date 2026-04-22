-- mkt_customer_segments
-- Grain: one row per customer_segment
-- Purpose: Aggregated view of RFM segments for marketing campaign targeting.
--          Shows segment size, revenue contribution, and behavioral averages.

SELECT
    customer_segment,
    COUNT(*)                                                     AS customer_count,
    ROUND(COUNT(*)::FLOAT / SUM(COUNT(*)) OVER () * 100, 1)     AS pct_of_customers,
    SUM(total_lifetime_revenue)                                  AS total_segment_revenue,
    ROUND(AVG(total_lifetime_revenue), 2)                        AS avg_clv,
    ROUND(AVG(avg_order_value), 2)                               AS avg_order_value,
    ROUND(AVG(total_orders), 1)                                  AS avg_orders_per_customer,
    ROUND(AVG(days_since_last_order), 0)                         AS avg_days_since_last_order,
    ROUND(AVG(avg_review_score), 2)                              AS avg_review_score,
    ROUND(AVG(late_delivery_rate) * 100, 1)                      AS avg_late_delivery_pct,
    COUNT(CASE WHEN is_active THEN 1 END)                        AS active_customers,
    ROUND(COUNT(CASE WHEN is_active THEN 1 END)::FLOAT
          / NULLIF(COUNT(*), 0) * 100, 1)                        AS pct_active

FROM {{ ref('dim_customers') }}
WHERE customer_segment IS NOT NULL
GROUP BY customer_segment
ORDER BY avg_clv DESC
