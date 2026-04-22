{#
  safe_divide(numerator, denominator, default_value)

  Division with zero-division guard. Returns default_value when denominator is
  zero or NULL instead of raising a division-by-zero error.

  Args:
    numerator:     The dividend expression.
    denominator:   The divisor expression.
    default_value: Value returned when denominator is 0 or NULL (default: 0).

  Usage:
    {{ safe_divide('total_revenue', 'order_count') }}
    {{ safe_divide('late_deliveries', 'total_deliveries', 'NULL') }}
#}

{% macro safe_divide(numerator, denominator, default_value=0) %}
    IFF(
        COALESCE({{ denominator }}, 0) = 0,
        {{ default_value }},
        {{ numerator }}::FLOAT / NULLIF({{ denominator }}, 0)
    )
{% endmacro %}
