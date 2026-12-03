INSERT INTO energy_gold.fact_price_hourly
SELECT
    d.time_key,
    p.country AS bidding_zone,
    p.price_eur_mwh
FROM energy_lake.silver_energy_charts_prices AS p
JOIN energy_gold.dim_time AS d
    ON d.timestamp_utc = p.timestamp_utc
LEFT JOIN energy_gold.fact_price_hourly AS existing
    ON existing.time_key = d.time_key
    AND existing.bidding_zone = p.country
WHERE p.country = 'CH'
  AND p.delivery_date >= '2024-01-01'
  AND p.interval_minutes = 60
  AND p.price_eur_mwh IS NOT NULL
  AND existing.time_key IS NULL;
