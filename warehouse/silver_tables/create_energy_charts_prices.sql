CREATE EXTERNAL TABLE `energy_lake.silver_energy_charts_prices`(
  `country` string,
  `timestamp_utc` timestamp,
  `interval_minutes` int,
  `price_eur_mwh` decimal(12,2))
PARTITIONED BY (
  `delivery_date` string)
ROW FORMAT SERDE
  'org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe'
STORED AS INPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat'
OUTPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat'
LOCATION
  's3://power-market-data-lake/silver/energy_charts/prices'
TBLPROPERTIES (
  'transient_lastDdlTime'='1794142207')
