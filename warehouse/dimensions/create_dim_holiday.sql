-- Run once. Do not blindly rerun CTAS if the table or output S3 path exists.
CREATE TABLE energy_gold.dim_holiday
WITH (
    format = 'PARQUET',
    external_location = 's3://power-market-data-lake/gold/dim_holiday/'
)
AS
SELECT
    holiday_date,
    holiday_name_local,
    holiday_name_english,
    canton_code,
    is_public_holiday
FROM energy_lake.silver_nager_date_holidays;
