{#
  cents_to_dollars(amount_cents)

  Converts an integer amount in cents to a FLOAT amount in dollars.
  Not directly used for Olist (which stores prices in BRL as decimals),
  but included as a utility for any source that stores monetary values
  as integers (e.g. payment processors, Stripe API).

  Usage:
    {{ cents_to_dollars('payment_amount_cents') }}
#}

{% macro cents_to_dollars(amount_cents) %}
    ({{ amount_cents }}::FLOAT / 100.0)
{% endmacro %}
