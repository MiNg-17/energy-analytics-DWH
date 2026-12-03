CREATE EXTERNAL TABLE `energy_gold.fact_price_hourly`(
  `time_key` bigint,
  `bidding_zone` string,
  `price_eur_mwh` decimal(12,2))
ROW FORMAT SERDE
  'org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe'
STORED AS INPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat'
OUTPUTFORMAT
  'org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat'
LOCATION
  's3://power-market-data-lake/gold/fact_price_hourly/'
TBLPROPERTIES (
  'auto.purge'='false',
  'has_encrypted_data'='false',
  'numFiles'='-1',
  'parquet.compression'='GZIP',
  'totalSize'='-1',
  'transactional'='false',
  'trino_query_id'='20261108_152620_00061_wuzyw',
  'trino_version'='0.215-24652-gd84aa1f')
