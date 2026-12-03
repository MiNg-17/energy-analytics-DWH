WITH months AS (
    SELECT month_start
    FROM UNNEST(
        sequence(
            DATE '2024-01-01',
            DATE '2025-12-01',
            INTERVAL '1' MONTH
        )
    ) AS m(month_start)
),
expected AS (
    SELECT
        month_start,
        date_diff(
            'hour',
            with_timezone(
                CAST(month_start AS timestamp),
                'Europe/Zurich'
            ),
            with_timezone(
                CAST(date_add('month', 1, month_start) AS timestamp),
                'Europe/Zurich'
            )
        ) AS expected_hours
    FROM months
),
prices AS (
    SELECT
        CAST(date_trunc('month', d.local_date) AS date) AS month_start,
        COUNT(DISTINCT p.time_key) AS price_hours
    FROM energy_gold.fact_price_hourly AS p
    JOIN energy_gold.dim_time AS d
        ON p.time_key = d.time_key
    WHERE p.bidding_zone = 'CH'
      AND p.price_eur_mwh IS NOT NULL
      AND d.local_date BETWEEN DATE '2024-01-01'
                           AND DATE '2025-12-31'
    GROUP BY 1
),
solar AS (
    SELECT
        CAST(date_trunc('month', d.local_date) AS date) AS month_start,
        COUNT(DISTINCT s.time_key) AS solar_hours
    FROM energy_gold.fact_solar_hourly AS s
    JOIN energy_gold.dim_time AS d
        ON s.time_key = d.time_key
    WHERE s.country = 'CH'
      AND s.solar_mw IS NOT NULL
      AND d.local_date BETWEEN DATE '2024-01-01'
                           AND DATE '2025-12-31'
    GROUP BY 1
)
SELECT
    e.month_start AS delivery_month,
    e.expected_hours,
    COALESCE(p.price_hours, 0) AS price_hours,
    COALESCE(s.solar_hours, 0) AS solar_hours,
    e.expected_hours - COALESCE(p.price_hours, 0)
        AS missing_price_hours,
    e.expected_hours - COALESCE(s.solar_hours, 0)
        AS missing_solar_hours
FROM expected AS e
LEFT JOIN prices AS p
    ON e.month_start = p.month_start
LEFT JOIN solar AS s
    ON e.month_start = s.month_start
ORDER BY e.month_start;
