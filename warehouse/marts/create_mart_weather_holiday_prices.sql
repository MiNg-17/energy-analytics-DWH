-- Run once after the Gold fact and dimension tables exist.
-- Intended as a convenient Tableau-ready dataset; it contains 2024-2025 hourly records.
CREATE TABLE energy_gold.mart_weather_holiday_prices
WITH (
    format = 'PARQUET',
    external_location = 's3://power-market-data-lake/gold/mart_weather_holiday_prices/'
)
AS
SELECT
    t.time_key,
    t.timestamp_utc,
    t.local_date,
    YEAR(t.local_date) AS year,
    t.local_month,
    t.local_hour,
    t.season,
    p.bidding_zone,
    CAST(p.price_eur_mwh AS DOUBLE) AS price_eur_mwh,
    w.temperature_2m,
    w.shortwave_radiation,
    w.precipitation,
    w.cloud_cover,
    COALESCE(h.is_public_holiday, FALSE) AS is_public_holiday,
    h.holiday_name_english,
    CASE
        WHEN h.holiday_date IS NOT NULL THEN 'Zurich Public Holiday'
        WHEN DAY_OF_WEEK(t.local_date) BETWEEN 1 AND 5 THEN 'Regular Weekday'
        ELSE 'Weekend'
    END AS day_type
FROM energy_gold.fact_price_hourly p
INNER JOIN energy_gold.dim_time t ON p.time_key = t.time_key
INNER JOIN energy_gold.fact_weather_hourly w ON p.time_key = w.time_key
LEFT JOIN energy_gold.dim_holiday h ON t.local_date = h.holiday_date
WHERE p.bidding_zone = 'CH'
  AND t.local_date BETWEEN DATE '2024-01-01' AND DATE '2025-12-31';
