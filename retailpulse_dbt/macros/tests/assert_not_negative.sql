{#
  assert_not_negative(model, column_name)

  Custom generic test: asserts that all values in a column are >= 0.
  Useful for monetary amounts, quantities, and count columns where
  negative values indicate a data quality issue.

  Usage in schema.yml:
    columns:
      - name: price
        tests:
          - assert_not_negative

  Returns: rows where the value is negative (test fails if any rows returned).
#}

{% test assert_not_negative(model, column_name) %}

    SELECT
        {{ column_name }} AS failing_value,
        COUNT(*) AS row_count
    FROM {{ model }}
    WHERE {{ column_name }} < 0
    GROUP BY 1

{% endtest %}
