CREATE EXTERNAL TABLE `energy_lake.silver_energy_charts_generation`(
  `country` string,
  `timestamp_utc` timestamp,
  `interval_minutes` int,
  `solar_mw` double)
PARTITIONED BY (
  `delivery_date` string)
ROW FORMAT SERDE
  'org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe'
STORED AS INPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat'
OUTPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat'
LOCATION
  's3://power-market-data-lake/silver/energy_charts/generation'
TBLPROPERTIES (
  'transient_lastDdlTime'='1794142213')
