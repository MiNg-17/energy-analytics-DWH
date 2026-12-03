-- Counts logical keys that occur more than once in the Gold fact tables.
-- Expected result: duplicate_keys = 0 for both tables.
SELECT 'fact_price_hourly' AS fact_table, COUNT(*) AS duplicate_keys
FROM (
    SELECT time_key, bidding_zone
    FROM energy_gold.fact_price_hourly
    GROUP BY time_key, bidding_zone
    HAVING COUNT(*) > 1
) AS p
UNION ALL
SELECT 'fact_solar_hourly', COUNT(*)
FROM (
    SELECT time_key, country
    FROM energy_gold.fact_solar_hourly
    GROUP BY time_key, country
    HAVING COUNT(*) > 1
) AS s;
