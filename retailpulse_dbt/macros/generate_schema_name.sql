{#
  generate_schema_name(custom_schema_name, node)

  Override of dbt's built-in schema naming macro.
  Ensures models are materialized into the correct schema based on the target
  environment, rather than appending the custom_schema to the profile schema.

  Behavior:
    - In production target: uses custom_schema directly (e.g. CORE, MARKETING, FINANCE)
    - In dev/ci targets: uses the profile schema (e.g. DEV_VIBHOR) for ALL models,
      keeping developer changes isolated to their personal schema.
    - In staging target: uses custom_schema directly.

  This pattern is the dbt recommended approach for multi-environment deployments.
  See: https://docs.getdbt.com/docs/build/custom-schemas
#}

{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if target.name in ('prod', 'staging') -%}
        {#- Production / staging: respect the custom_schema defined in dbt_project.yml -#}
        {%- if custom_schema_name is none -%}
            {{ default_schema | trim }}
        {%- else -%}
            {{ custom_schema_name | trim | upper }}
        {%- endif -%}

    {%- else -%}
        {#- Dev / CI: all models land in the developer's personal schema -#}
        {#- This prevents dev changes from polluting shared schemas -#}
        {{ default_schema | trim }}

    {%- endif -%}

{%- endmacro %}
