CREATE EXTERNAL TABLE IF NOT EXISTS energy_lake.silver_nager_date_holidays (
    holiday_date DATE,
    holiday_name_local STRING,
    holiday_name_english STRING,
    canton_code STRING,
    is_public_holiday BOOLEAN
)
STORED AS PARQUET
LOCATION 's3://power-market-data-lake/silver/nager_date/zurich_public_holidays/';
