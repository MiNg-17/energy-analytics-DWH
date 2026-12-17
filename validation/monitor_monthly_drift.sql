-- Monitoring of data drift and anomalies in the hourly Gold facts.
-- Compares each month with the same month of the previous year, so that the normal
-- seasonal pattern is not reported as drift.
--
-- CHECK does not mean that a value is wrong. It marks a month that someone should look at.
--   not loaded    : no price and no solar rows exist for the month
--   missing hours : price or solar rows are missing for the month
--   price drift   : monthly mean price differs by more than 50 % from the previous year
--   solar drift   : monthly mean solar generation differs by more than 50 %
--   price range   : a price lies outside -500 to 1000 EUR/MWh (project threshold)
-- All thresholds are project assumptions. Only completed months are shown.
--
-- Result in Athena (17.12.2026):
--   2025: price drift in January, February, March and July; solar drift in April and June.
--   2026: price drift in June, August, September and October.
--   November 2026: 1,224 price and solar values were missing (15-minute source prices,
--   and dim_time probably not extended in time). After the corrected load and a new run on
--   17.12.2026, 1 price hour is missing because the source delivers only one quarter-hour.

WITH hourly AS (
    SELECT
        date_trunc('month', t.local_date) AS delivery_month,
        CAST(p.price_eur_mwh AS double)   AS price,
        CAST(s.solar_mw AS double)        AS solar_mw
    FROM energy_gold.dim_time t
    LEFT JOIN energy_gold.fact_price_hourly p
      ON p.time_key = t.time_key AND p.bidding_zone = 'CH'
    LEFT JOIN energy_gold.fact_solar_hourly s
      ON s.time_key = t.time_key AND s.country = 'CH'
    WHERE t.local_date >= DATE '2024-01-01'
      AND t.local_date < date_trunc('month', current_date)
),
monthly AS (
    SELECT
        delivery_month,
        COUNT(*)                                        AS expected_hours,
        COUNT(*) - COUNT(price)                         AS missing_price_hours,
        COUNT(*) - COUNT(solar_mw)                      AS missing_solar_hours,
        AVG(price)                                      AS avg_price,
        AVG(solar_mw)                                   AS avg_solar_mw,
        COUNT(CASE WHEN price < -500 OR price > 1000 THEN 1 END) AS hours_out_of_range
    FROM hourly
    GROUP BY delivery_month
),
compared AS (
    SELECT
        m.*,
        y.avg_price                                        AS avg_price_prev_year,
        100.0 * (m.avg_price / y.avg_price - 1)            AS price_change_pct,
        100.0 * (m.avg_solar_mw / y.avg_solar_mw - 1)      AS solar_change_pct
    FROM monthly m
    LEFT JOIN monthly y
      ON y.delivery_month = m.delivery_month - INTERVAL '1' YEAR
)
SELECT
    delivery_month,
    missing_price_hours + missing_solar_hours AS missing_hours,
    ROUND(avg_price, 2)           AS avg_price,
    ROUND(avg_price_prev_year, 2) AS avg_price_prev_year,
    ROUND(price_change_pct, 1)    AS price_change_pct,
    ROUND(solar_change_pct, 1)    AS solar_change_pct,
    CASE
        WHEN missing_price_hours = expected_hours
         AND missing_solar_hours = expected_hours          THEN 'CHECK: month not loaded'
        WHEN missing_price_hours + missing_solar_hours > 0 THEN 'CHECK: missing hours'
        WHEN hours_out_of_range > 0                        THEN 'CHECK: price range'
        WHEN ABS(price_change_pct) > 50                    THEN 'CHECK: price drift'
        WHEN ABS(solar_change_pct) > 50                    THEN 'CHECK: solar drift'
        WHEN avg_price_prev_year IS NULL                   THEN 'no previous year'
        ELSE 'OK'
    END AS status
FROM compared
ORDER BY delivery_month;
