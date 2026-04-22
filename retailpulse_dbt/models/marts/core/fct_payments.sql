{{
    config(
        materialized        = 'incremental',
        unique_key          = 'payment_sk',
        incremental_strategy = 'merge',
        cluster_by          = ['order_date_sk'],
        incremental_predicates = [
            "DBT_INTERNAL_DEST.order_date >= dateadd(day, -3, current_date())"
        ],
        on_schema_change    = 'sync_all_columns',
        tags                = ['incremental', 'fact', 'core']
    )
}}

-- fct_payments
-- Grain: one row per (order_id, payment_sequential)
-- Captures payment mix and installment data per order

WITH payments AS (
    SELECT * FROM {{ ref('stg_olist__order_payments') }}
),

orders AS (
    SELECT order_id, order_date, order_purchased_at FROM {{ ref('int_orders__enriched') }}
),

payment_labels AS (
    SELECT payment_type_code, payment_type_label, is_digital, allows_installments
    FROM {{ ref('payment_type_labels') }}
),

dates AS (
    SELECT date_sk, full_date FROM {{ ref('dim_dates') }}
),

final AS (
    SELECT
        -- Surrogate key
        {{ generate_surrogate_key(['p.order_id', 'p.payment_sequential']) }}  AS payment_sk,

        -- Natural keys
        p.order_id,
        p.payment_sequential,

        -- Foreign keys
        d.date_sk                                                  AS order_date_sk,

        -- Payment attributes
        p.payment_type,
        COALESCE(pl.payment_type_label, p.payment_type)           AS payment_type_label,
        COALESCE(pl.is_digital, FALSE)                            AS is_digital_payment,
        COALESCE(pl.allows_installments, FALSE)                   AS allows_installments,
        p.payment_installments,
        p.payment_value,

        -- Derived
        {{ safe_divide('p.payment_value', 'NULLIF(p.payment_installments, 0)') }}
                                                                   AS avg_installment_value,

        -- Time dimension
        o.order_date,
        o.order_purchased_at,

        -- Metadata
        CURRENT_TIMESTAMP()                                        AS dbt_updated_at

    FROM payments      AS p
    LEFT JOIN orders         AS o  ON p.order_id     = o.order_id
    LEFT JOIN payment_labels AS pl ON p.payment_type  = pl.payment_type_code
    LEFT JOIN dates          AS d  ON o.order_date    = d.full_date
)

SELECT * FROM final

{% if is_incremental() %}
    WHERE order_date >= DATEADD('day', -3, CURRENT_DATE())
{% endif %}
