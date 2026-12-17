-- Load missing hourly prices into Gold. Safe to repeat: existing keys are not changed.
-- Energy-Charts delivers Swiss prices in 15-minute intervals since 04.11.2026.
-- Each Gold price is the mean of the four quarter-hours. Incomplete hours are not loaded.
-- Hourly source days (up to 25 rows per day) are used unchanged, because a mixed month
-- is labelled with interval_minutes = 15 even for its hourly days.
INSERT INTO energy_gold.fact_price_hourly
WITH quarter_hours AS (
    SELECT
        country,
        timestamp_utc,
        price_eur_mwh,
        COUNT(*) OVER (PARTITION BY country, delivery_date) AS rows_per_day
    FROM energy_lake.silver_energy_charts_prices
    WHERE country = 'CH'
      AND delivery_date >= '2024-01-01'
      AND price_eur_mwh IS NOT NULL
),
hourly AS (
    SELECT
        country,
        date_trunc('hour', timestamp_utc) AS hour_utc,
        CAST(AVG(CAST(price_eur_mwh AS double)) AS decimal(12, 2)) AS price_eur_mwh
    FROM quarter_hours
    GROUP BY country, date_trunc('hour', timestamp_utc)
    HAVING COUNT(*) = 4 OR (COUNT(*) = 1 AND MAX(rows_per_day) <= 25)
)
SELECT
    d.time_key,
    h.country AS bidding_zone,
    h.price_eur_mwh
FROM hourly AS h
JOIN energy_gold.dim_time AS d
    ON d.timestamp_utc = h.hour_utc
LEFT JOIN energy_gold.fact_price_hourly AS existing
    ON existing.time_key = d.time_key
    AND existing.bidding_zone = h.country
WHERE existing.time_key IS NULL;
