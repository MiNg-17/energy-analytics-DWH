CREATE EXTERNAL TABLE IF NOT EXISTS energy_lake.silver_open_meteo_weather (
    time_key BIGINT,
    timestamp_utc TIMESTAMP,
    local_date DATE,
    local_hour INT,
    location_id STRING,
    temperature_2m DOUBLE,
    shortwave_radiation DOUBLE,
    precipitation DOUBLE,
    cloud_cover DOUBLE
)
STORED AS PARQUET
LOCATION 's3://power-market-data-lake/silver/open_meteo/weather_hourly/';
