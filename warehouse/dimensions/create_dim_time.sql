CREATE EXTERNAL TABLE `energy_gold.dim_time`(
  `time_key` bigint,
  `timestamp_utc` timestamp,
  `local_date` date,
  `local_hour` bigint,
  `weekday_number` bigint,
  `local_month` bigint,
  `season` varchar(6))
ROW FORMAT SERDE
  'org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe'
STORED AS INPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat'
OUTPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat'
LOCATION
  's3://power-market-data-lake/gold/dim_time/'
TBLPROPERTIES (
  'auto.purge'='false',
  'has_encrypted_data'='false',
  'numFiles'='-1',
  'parquet.compression'='GZIP',
  'totalSize'='-1',
  'transactional'='false',
  'trino_query_id'='20261108_151835_00016_iqbcp',
  'trino_version'='0.215-24652-gd84aa1f')
