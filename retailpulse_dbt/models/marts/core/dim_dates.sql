-- dim_dates
-- Grain: one row per calendar day (2016–2030)
-- Materialization: table (full-refresh, generated once — never changes)
-- Note: Generated via date_spine_generator macro. No source dependency.

WITH date_spine AS (
    {{ date_spine_generator(
        start_date = "'2016-01-01'",
        end_date   = "'2030-12-31'",
        datepart   = "day"
    ) }}
),

brazil_states AS (
    SELECT state_abbr, region FROM {{ ref('brazil_states') }}
),

final AS (
    SELECT
        -- Surrogate key: integer YYYYMMDD for fast joins
        TO_NUMBER(TO_CHAR(date_day, 'YYYYMMDD'))       AS date_sk,

        -- Natural key
        date_day                                        AS full_date,

        -- Day attributes
        DATE_PART('dayofweek', date_day)::INT           AS day_of_week_num,   -- 0=Sun, 6=Sat
        DAYNAME(date_day)                               AS day_name,           -- 'Monday'
        DATE_PART('day', date_day)::INT                 AS day_of_month,
        DATE_PART('dayofyear', date_day)::INT           AS day_of_year,
        IFF(DAYOFWEEKISO(date_day) IN (6, 7), TRUE, FALSE)  AS is_weekend,

        -- Week attributes
        DATE_PART('week', date_day)::INT                AS week_of_year,
        DATE_TRUNC('week', date_day)                    AS week_start_date,

        -- Month attributes
        DATE_PART('month', date_day)::INT               AS month_number,
        MONTHNAME(date_day)                             AS month_name,        -- 'January'
        DATE_TRUNC('month', date_day)                   AS month_start_date,

        -- Quarter attributes
        DATE_PART('quarter', date_day)::INT             AS quarter_number,
        CONCAT('Q', DATE_PART('quarter', date_day)::INT)  AS quarter_name,
        DATE_TRUNC('quarter', date_day)                 AS quarter_start_date,

        -- Year attributes
        DATE_PART('year', date_day)::INT                AS year_number,
        DATE_TRUNC('year', date_day)                    AS year_start_date,

        -- Relative flags (useful for dashboard "last 30 days" filters)
        DATEDIFF('day', date_day, CURRENT_DATE())       AS days_ago,
        date_day = CURRENT_DATE()                       AS is_today,
        date_day <= CURRENT_DATE()                      AS is_past_or_today,

        -- Epoch reference
        DATEDIFF('day', '1970-01-01'::DATE, date_day)  AS days_since_epoch

    FROM date_spine
)

SELECT * FROM final
ORDER BY date_sk
