-- dim_customers
-- Grain: one row per customer_unique_id
-- Materialization: table (full-refresh — ~100k rows, fast to rebuild)
-- Note: customer_unique_id is the true unique customer key in Olist.
--       customer_id is order-scoped and not suitable for customer analytics.

WITH customers AS (
    -- Deduplicate to customer_unique_id grain (many customer_ids per unique customer)
    SELECT
        customer_unique_id,
        MAX(customer_id)            AS customer_id_sample,  -- arbitrary, for traceability
        MAX(customer_city)          AS customer_city,
        MAX(customer_state)         AS customer_state,
        MAX(customer_zip_code_prefix) AS customer_zip_code_prefix
    FROM {{ ref('stg_olist__customers') }}
    GROUP BY customer_unique_id
),

clv AS (
    SELECT * FROM {{ ref('int_customers__lifetime_value') }}
),

states AS (
    SELECT state_abbr, state_name, region FROM {{ ref('brazil_states') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['c.customer_unique_id']) }}  AS customer_sk,

        -- Natural key
        c.customer_unique_id,

        -- Location
        c.customer_city,
        c.customer_state,
        COALESCE(s.state_name, c.customer_state)               AS customer_state_name,
        COALESCE(s.region, 'Unknown')                          AS customer_region,
        c.customer_zip_code_prefix,

        -- CLV and behavioral attributes
        COALESCE(clv.total_orders, 0)                          AS total_orders,
        COALESCE(clv.total_lifetime_revenue, 0)                AS total_lifetime_revenue,
        COALESCE(clv.avg_order_value, 0)                       AS avg_order_value,
        clv.first_order_date,
        clv.most_recent_order_date,
        clv.days_since_last_order,
        COALESCE(clv.is_active, FALSE)                         AS is_active,

        -- RFM segmentation
        clv.customer_segment,
        clv.r_score,
        clv.f_score,
        clv.m_score,
        clv.rfm_total,

        -- Satisfaction
        clv.avg_review_score,
        clv.late_delivery_rate,

        -- Metadata
        CURRENT_TIMESTAMP()                                    AS dbt_updated_at

    FROM customers AS c
    LEFT JOIN clv    ON c.customer_unique_id = clv.customer_unique_id
    LEFT JOIN states AS s ON c.customer_state = s.state_abbr
)

SELECT * FROM final
