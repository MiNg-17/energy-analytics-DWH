-- RQ2: Pearson correlations of Swiss electricity prices with Zurich temperature
-- and shortwave solar radiation. Descriptive, not causal.
SELECT
    YEAR(t.local_date) AS year,
    COUNT(*) AS matched_hours,
    ROUND(CORR(CAST(p.price_eur_mwh AS DOUBLE), w.temperature_2m), 3)
        AS corr_price_temperature,
    ROUND(CORR(CAST(p.price_eur_mwh AS DOUBLE), w.shortwave_radiation), 3)
        AS corr_price_solar_radiation,
    ROUND(AVG(w.temperature_2m), 2) AS avg_temperature,
    ROUND(AVG(w.shortwave_radiation), 2) AS avg_solar_radiation,
    ROUND(AVG(CAST(p.price_eur_mwh AS DOUBLE)), 2) AS avg_price_eur_mwh
FROM energy_gold.fact_price_hourly p
INNER JOIN energy_gold.fact_weather_hourly w ON p.time_key = w.time_key
INNER JOIN energy_gold.dim_time t ON p.time_key = t.time_key
WHERE p.bidding_zone = 'CH'
  AND t.local_date BETWEEN DATE '2024-01-01' AND DATE '2025-12-31'
GROUP BY YEAR(t.local_date)
ORDER BY year;
