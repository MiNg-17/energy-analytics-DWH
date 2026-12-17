# AWS Configuration

## General

| Setting | Value |
|---|---|
| Region | us-east-1 |
| S3 bucket | power-market-data-lake |
| Data catalog | AwsDataCatalog |
| Silver database | energy_lake |
| Gold database | energy_gold |
| Athena workgroup | primary |
| Athena query results | s3://power-market-data-lake/athena-results/ |

## Storage

- bronze/energy_charts/ — Original JSON responses
- silver/energy_charts/prices/ — Price data in Parquet
- silver/energy_charts/generation/ — Solar generation in Parquet
- gold/dim_time/ — Shared hourly time dimension
- gold/fact_price_hourly/ — Hourly price facts
- gold/fact_solar_hourly/ — Hourly solar generation facts

Silver Energy-Charts tables are partitioned by delivery_date.

## Energy-Charts Lambda

| Setting | Value |
|---|---|
| Function | power-market-ingest-energy-charts |
| Runtime | Python 3.13 |
| Handler | lambda_function.lambda_handler |
| HTTP request timeout | 15 seconds |
| Execution role | power-market-ingest-energy-charts-role-nncqgm2s |

API base URL: https://api.energy-charts.info/v2

Requests:

- /price with bzn=CH
- /public_power with country=ch

The function accepts dataset, start and end parameters.
It also supports action=previous_month with scheduled_time.

## Energy-Charts Glue Job

| Setting | Value |
|---|---|
| Job | power-market-energy-charts-to-silver |
| Glue version | 6.0 |
| Worker type | G.1X |
| Workers | 2 |
| Maximum concurrent runs | 1 |
| Retries | 0 |
| Job bookmarks | Disabled |
| Spark session time zone | UTC |
| Execution role | AWSGlueServiceRole-PowerMarketSilver |

Required arguments:

- --start_date: YYYY-MM-DD
- --end_date: YYYY-MM-DD

The job reads Bronze JSON files and replaces the requested daily
Silver partitions with Parquet output.

## Step Functions

Both state machines use Standard workflows.

### Energy-Charts Pipeline

- Name: power-market-energy-charts-backfill
- Execution role:
  StepFunctions-power-market-energy-charts-backfill-role-l10es31i3
- Definition:
  orchestration/step_functions/energy_charts_pipeline.json
- Monthly Map concurrency: 1

Processing sequence:

1. Read explicit monthly ranges or calculate the previous month.
2. Retrieve prices and generation.
3. Run the Glue transformation and wait for completion.
4. Register Silver partitions.
5. Load missing Gold price and solar fact keys.

### Shared Time Dimension

- Name: power-market-refresh-dim-time
- Execution role:
  StepFunctions-power-market-refresh-dim-time-role-o5d2p8n8h
- Definition:
  orchestration/step_functions/refresh_dim_time.json
- X-Ray tracing: Disabled

The workflow adds missing UTC hours from 2024-01-01 through the end
of the current Zurich calendar day.

## Monthly Schedule

| Setting | Value |
|---|---|
| Schedule | power-market-energy-charts-monthly |
| Target | power-market-energy-charts-backfill |
| Expression | cron(0 10 3 * ? *) |
| Time zone | Europe/Zurich |
| Execution | Third day of each month at 10:00 |
| Flexible time window | Off |

Target input:

{
  "scheduled_time": "<aws.scheduler.scheduled-time>"
}

The workflow processes the previous complete calendar month.

## Gold Loading

Fact loads select Swiss observations from 2024-01-01 onwards with
non-null measures. Solar uses 60-minute observations. Prices are stored
hourly, and four 15-minute prices are averaged.

Only missing target keys are inserted. Existing values are not
automatically updated after source corrections.

## Shared Time Dimension Schedule

- Schedule name: power-market-dim-time-daily
- Target: power-market-refresh-dim-time
- Status: Enabled