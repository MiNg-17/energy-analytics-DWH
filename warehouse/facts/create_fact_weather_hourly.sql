-- Run once, after registering the Silver tables and building energy_gold.dim_time.
-- CTAS writes Parquet data. Do not blindly rerun if table or S3 path exists.
CREATE TABLE energy_gold.fact_weather_hourly
WITH (
    format = 'PARQUET',
    external_location = 's3://power-market-data-lake/gold/fact_weather_hourly/'
)
AS
SELECT
    w.time_key,
    w.location_id,
    w.temperature_2m,
    w.shortwave_radiation,
    w.precipitation,
    w.cloud_cover
FROM energy_lake.silver_open_meteo_weather w
INNER JOIN energy_gold.dim_time t
    ON w.time_key = t.time_key;
