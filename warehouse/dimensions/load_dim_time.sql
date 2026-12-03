INSERT INTO energy_gold.dim_time
WITH bounds AS (
    SELECT
        DATE '2024-01-01' AS start_date,
        CAST(
            at_timezone(current_timestamp, 'Europe/Zurich') AS date
        ) AS end_date
),
utc_hours AS (
    SELECT
        date_add(
            'hour', hour_offset, CAST(utc_day AS timestamp)
        ) AS timestamp_utc,
        start_date,
        end_date
    FROM bounds
    CROSS JOIN UNNEST(
        sequence(
            date_add('day', -1, start_date),
            end_date,
            INTERVAL '1' DAY
        )
    ) AS d(utc_day)
    CROSS JOIN UNNEST(sequence(0, 23)) AS h(hour_offset)
),
local_hours AS (
    SELECT
        timestamp_utc,
        at_timezone(
            with_timezone(timestamp_utc, 'UTC'),
            'Europe/Zurich'
        ) AS zurich_time,
        start_date,
        end_date
    FROM utc_hours
)
SELECT
    date_diff(
        'hour',
        TIMESTAMP '1970-01-01 00:00:00',
        h.timestamp_utc
    ) AS time_key,
    h.timestamp_utc,
    CAST(h.zurich_time AS date) AS local_date,
    hour(h.zurich_time) AS local_hour,
    day_of_week(h.zurich_time) AS weekday_number,
    month(h.zurich_time) AS local_month,
    CASE
        WHEN month(h.zurich_time) IN (12, 1, 2) THEN 'Winter'
        WHEN month(h.zurich_time) IN (3, 4, 5) THEN 'Spring'
        WHEN month(h.zurich_time) IN (6, 7, 8) THEN 'Summer'
        ELSE 'Autumn'
    END AS season
FROM local_hours AS h
LEFT JOIN energy_gold.dim_time AS existing
    ON existing.timestamp_utc = h.timestamp_utc
WHERE CAST(h.zurich_time AS date)
      BETWEEN h.start_date AND h.end_date
  AND existing.timestamp_utc IS NULL;
