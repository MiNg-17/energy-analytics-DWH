INSERT INTO energy_gold.fact_solar_hourly
SELECT
    d.time_key,
    g.country,
    g.solar_mw
FROM energy_lake.silver_energy_charts_generation AS g
JOIN energy_gold.dim_time AS d
    ON d.timestamp_utc = g.timestamp_utc
LEFT JOIN energy_gold.fact_solar_hourly AS existing
    ON existing.time_key = d.time_key
    AND existing.country = g.country
WHERE g.country = 'CH'
  AND g.delivery_date >= '2024-01-01'
  AND g.interval_minutes = 60
  AND g.solar_mw IS NOT NULL
  AND existing.time_key IS NULL;
