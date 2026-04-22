{#
  date_spine_generator(start_date, end_date, datepart)

  Generates a date spine (series of dates) using dbt_utils.date_spine().
  Used to build dim_dates and ensure fact tables have a complete date dimension
  with no gaps, even on days with no transactions.

  Args:
    start_date: Start date as a string (default: '2016-01-01' — Olist dataset start)
    end_date:   End date as a string (default: '2030-12-31' — future-proofed)
    datepart:   Granularity of the spine ('day', 'month', 'year')

  Usage:
    {{ date_spine_generator() }}
    {{ date_spine_generator(start_date='2020-01-01', end_date='2025-12-31') }}

  Returns: SQL for the date spine CTE (use inside a WITH block)
#}

{% macro date_spine_generator(
    start_date = "'2016-01-01'",
    end_date   = "'2030-12-31'",
    datepart   = "day"
) %}

    {{ dbt_utils.date_spine(
        datepart = datepart,
        start_date = start_date,
        end_date = end_date
    ) }}

{% endmacro %}
