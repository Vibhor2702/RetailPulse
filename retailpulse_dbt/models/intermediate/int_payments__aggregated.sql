-- int_payments__aggregated
-- Grain: one row per order_id
-- Purpose: Roll up multi-row payment records to order grain for fct_orders enrichment.

WITH payments AS (
    SELECT * FROM {{ ref('stg_olist__order_payments') }}
),

aggregated AS (
    SELECT
        order_id,

        -- Total payment value across all payment records for the order
        SUM(payment_value)                                             AS total_payment_value,

        -- Payment mix (for mart analysis)
        COUNT(DISTINCT payment_type)                                   AS payment_type_count,
        MAX(payment_installments)                                      AS max_payment_installments,

        -- Primary payment type (highest value)
        FIRST_VALUE(payment_type) OVER (
            PARTITION BY order_id
            ORDER BY payment_value DESC
        )                                                              AS primary_payment_type,

        -- Flags
        MAX(CASE WHEN payment_type = 'credit_card' THEN 1 ELSE 0 END) AS has_credit_card,
        MAX(CASE WHEN payment_type = 'boleto'      THEN 1 ELSE 0 END) AS has_boleto,
        MAX(CASE WHEN payment_type = 'voucher'     THEN 1 ELSE 0 END) AS has_voucher,
        MAX(CASE WHEN payment_type = 'debit_card'  THEN 1 ELSE 0 END) AS has_debit_card

    FROM payments
    GROUP BY order_id
)

-- Deduplicate: FIRST_VALUE window function can produce duplicates per order
SELECT DISTINCT
    order_id,
    total_payment_value,
    payment_type_count,
    max_payment_installments,
    primary_payment_type,
    has_credit_card::BOOLEAN AS has_credit_card,
    has_boleto::BOOLEAN      AS has_boleto,
    has_voucher::BOOLEAN     AS has_voucher,
    has_debit_card::BOOLEAN  AS has_debit_card
FROM aggregated
