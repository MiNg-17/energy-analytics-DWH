-- RQ1: Swiss day-ahead prices on Zurich public holidays versus ordinary weekdays.
-- Weekends excluded. Holiday classification comes from the Zurich cantonal holiday table.
SELECT
    YEAR(t.local_date) AS year,
    p.bidding_zone,
    CASE WHEN h.holiday_date IS NOT NULL
         THEN 'Zurich Public Holiday' ELSE 'Regular Weekday' END AS day_type,
    COUNT(*) AS total_hours,
    COUNT(DISTINCT t.local_date) AS total_days,
    ROUND(AVG(CAST(p.price_eur_mwh AS DOUBLE)), 2) AS avg_price_eur_mwh,
    ROUND(APPROX_PERCENTILE(CAST(p.price_eur_mwh AS DOUBLE), 0.5), 2)
        AS median_price_eur_mwh
FROM energy_gold.fact_price_hourly p
INNER JOIN energy_gold.dim_time t ON p.time_key = t.time_key
LEFT JOIN energy_gold.dim_holiday h ON t.local_date = h.holiday_date
WHERE t.local_date BETWEEN DATE '2024-01-01' AND DATE '2025-12-31'
  AND DAY_OF_WEEK(t.local_date) BETWEEN 1 AND 5
GROUP BY
    YEAR(t.local_date), p.bidding_zone,
    CASE WHEN h.holiday_date IS NOT NULL
         THEN 'Zurich Public Holiday' ELSE 'Regular Weekday' END
ORDER BY year, bidding_zone, day_type;
