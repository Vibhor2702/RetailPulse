{#
  generate_surrogate_key(field_list)

  Thin wrapper over dbt_utils.generate_surrogate_key() that documents intent.
  Generates a deterministic MD5 hash from a list of fields, producing a
  stable surrogate key that is safe for incremental model merge strategies.

  Usage:
    {{ generate_surrogate_key(['order_id', 'customer_id']) }}

  Notes:
    - NULL fields are coerced to the string 'MISSING' before hashing to ensure
      consistent key generation when nullable fields are involved.
    - For surrogate keys on single-column natural keys, use the source key
      directly rather than hashing (no benefit to hashing a UUID).
#}

{% macro generate_surrogate_key(field_list) %}
    {{ return(dbt_utils.generate_surrogate_key(field_list)) }}
{% endmacro %}
