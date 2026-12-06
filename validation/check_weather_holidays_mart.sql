-- Verified output on 2026-12-05:
-- total_hours=17544, unique_hours=17544, holiday_days=18,
-- holiday_hours=432, missing_values=0, first_date=2024-01-01, last_date=2025-12-31.
SELECT
    COUNT(*) AS total_hours,
    COUNT(DISTINCT time_key) AS unique_hours,
    COUNT(DISTINCT CASE WHEN is_public_holiday THEN local_date END) AS holiday_days,
    COUNT_IF(is_public_holiday) AS holiday_hours,
    COUNT_IF(
        price_eur_mwh IS NULL OR temperature_2m IS NULL
        OR shortwave_radiation IS NULL
    ) AS missing_values,
    MIN(local_date) AS first_date,
    MAX(local_date) AS last_date
FROM energy_gold.mart_weather_holiday_prices;
