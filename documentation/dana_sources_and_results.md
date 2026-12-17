# Open-Meteo and Nager.Date: Zurich weather and public holidays

**Contributor:** Dana Srdic  
**Project:** Swiss Energy Analytics (HSLU Data Warehouse and Data Lake)  
**Analysis period:** 1 January 2024 – 31 December 2025

## Purpose

This component supports two descriptive research questions:

- **RQ1:** How do Swiss day-ahead electricity prices differ on Zurich public holidays compared with regular weekdays?
- **RQ2:** How are hourly Swiss day-ahead electricity prices associated with temperature and shortwave solar radiation in Zurich?

The component extends the shared Energy-Charts price fact and `dim_time` created by the team. It does **not** modify those existing tables.

## Data acquisition: Bronze layer

**Open-Meteo historical API (ERA5).** AWS Lambda function `power-market-ingest-open-meteo` requests hourly historical weather for Zurich, specifying latitude 47.3769 and longitude 8.5417. Variables: `temperature_2m` (°C), `shortwave_radiation` (W/m²), `precipitation` (mm), `cloud_cover` (%). Requests use `timezone=Europe/Zurich` and `timeformat=unixtime` so that absolute instants can be reconciled with UTC `time_key`. Original JSON responses are stored without modification in S3:

- `bronze/open_meteo/weather_zh_2024-01-01_to_2024-01-31.json` – 744 hours
- `bronze/open_meteo/weather_zh_2024-02-01_to_2025-12-31.json` – 16,800 hours

Together these files contain **17,544 hours** covering the complete 2024–2025 Zurich-local calendar period. The API may return coordinates snapped to the underlying weather grid rather than exactly the requested coordinates.

**Nager.Date public holidays API v3.** AWS Lambda function `power-market-ingest-nager-date` requests annual JSON responses for Switzerland (2024 and 2025) at `https://date.nager.at/api/v3/PublicHolidays/{year}/CH`. The full source responses are stored unchanged as `bronze/nager_date/public_holidays_ch_2024.json` and `bronze/nager_date/public_holidays_ch_2025.json`. The use of API v3 is intentional: the v4 historical request attempted in testing returned HTTP 400. Zurich holidays are selected using public holiday type and either `global=true` or canton membership in `counties` (`CH-ZH`).

Both Lambda functions were invoked manually for the historical backfill. Automated recurring ingestion for these two sources has **not** been implemented or verified; it should not be described as already scheduled.

## Transformation: Silver layer

Glue Spark job `power-market-weather-holidays-to-silver` reads the raw JSON responses from the source-specific Bronze prefixes and writes Parquet data to:

- `silver/open_meteo/weather_hourly/`
- `silver/nager_date/zurich_public_holidays/`

For weather, `arrays_zip` pairs each hourly Unix timestamp with the four aligned weather variables; `explode` normalises them to one record per hour. UTC timestamps and Zurich-local date/hour attributes are computed with the Spark SQL session time zone set to UTC. The `time_key` is the integer number of hours since the Unix epoch and is compatible with the team's shared `energy_gold.dim_time`.

For holidays, the job retains public holidays applicable throughout Switzerland or to Zurich (`CH-ZH`), converts the date to a `DATE` type, removes duplicate dates, and produces a canton-specific dimension. The holiday table contains **nine unique dates in 2024 and nine in 2025**.

The first Glue execution failed because the shared execution role `AWSGlueServiceRole-PowerMarketSilver` did not allow reads from the new Bronze prefixes. The role policy was extended with least-scope paths for `bronze/open_meteo/`, `bronze/nager_date/`, `silver/open_meteo/`, and `silver/nager_date/`, keeping the Energy-Charts permissions intact. The subsequent Glue execution succeeded.

## Data catalogue and Gold model

Athena/Glue Data Catalog Silver tables:

- `energy_lake.silver_open_meteo_weather`
- `energy_lake.silver_nager_date_holidays`

New Gold tables:

- `energy_gold.fact_weather_hourly` (`time_key`, `location_id`, four weather measures)
- `energy_gold.dim_holiday` (holiday date, name, canton, public-holiday flag)
- `energy_gold.mart_weather_holiday_prices` (one hourly, Tableau-ready joined dataset with price, Zurich weather, Zurich-local time fields, and day type)

The mart joins `fact_price_hourly`, shared `dim_time`, and `fact_weather_hourly` on the hourly `time_key` and attaches holidays on Zurich-local `local_date`. A left join ensures regular weekdays and weekends remain available with `is_public_holiday=false`. Gold CTAS outputs are stored as Parquet in the `gold/` prefix.

**Reprocessing caveat:** CTAS statements are initial creation scripts, not idempotent update pipelines. To refresh the mart after upstream corrections, a controlled table/data refresh is needed, not a blind rerun of CTAS.

## Validation results (Athena)

Validation executed on 5 December 2026:

| Check | Result |
|---|---:|
| Weather observation hours | 17,544 |
| Distinct weather `time_key` values | 17,544 |
| Hourly weather-price matches | 17,544 |
| Hourly weather-`dim_time` matches | 17,544 |
| Unique Zurich public holidays (2024) | 9 |
| Unique Zurich public holidays (2025) | 9 |
| Joined mart rows | 17,544 |
| Unique mart `time_key` values | 17,544 |
| Unique holiday dates in the mart | 18 |
| Hours flagged as holidays in the mart | 432 |
| Missing price, temperature, or solar radiation values in the mart | 0 |
| Mart local-date range | 2024-01-01 to 2025-12-31 |

These checks support completeness, unique hourly keys, and non-null core analytical variables within the examined period. They do not establish overall source accuracy or eliminate confounding in descriptive analyses.

## RQ1 – Public holidays versus regular weekdays

Average Swiss day-ahead prices (EUR/MWh) among Monday–Friday observations:

| Year | Regular weekdays | Zurich public holidays | Difference | Relative difference |
|---|---:|---:|---:|---:|
| 2024 | 82.90 | 57.19 | -25.71 | -31.0% |
| 2025 | 109.16 | 72.29 | -36.87 | -33.8% |

There are 9 public-holiday days / 216 hourly observations in each year under this filter. Holiday medians were **51.50 EUR/MWh** (2024) and **87.09 EUR/MWh** (2025), versus **78.75 EUR/MWh** and **107.89 EUR/MWh** for regular weekdays. Lower holiday prices are a descriptive association, not evidence of a causal holiday effect. Holiday and weekday groups differ in date, seasonality, electricity demand, and potentially other characteristics.

## RQ2 – Weather–price relationships

Pearson correlations using Swiss price and Zurich weather at an hourly resolution:

| Year | Matched hours | Corr(price, temperature) | Corr(price, solar radiation) | Mean temperature | Mean solar radiation |
|---|---:|---:|---:|---:|---:|
| 2024 | 8,784 | -0.498 | -0.427 | 11.78 °C | 137.38 W/m² |
| 2025 | 8,760 | -0.534 | -0.591 | 11.25 °C | 147.82 W/m² |

The correlations are negative in both years, with a stronger negative solar radiation association in 2025. Hourly temperature and radiation correlate with seasonal/daylight patterns; this simple analysis does not isolate an independent weather effect and does not establish causality.

## Integration and limitations

- The `mart_weather_holiday_prices` table is **ready as an analytical input** for a team Tableau design meeting. A Tableau dashboard has not yet been implemented for this component.
- Data uses an ERA5 weather grid for Zurich, not direct observations at each business location.
- Weather is locally representative rather than measuring national Swiss weather or generation.
- Holiday selection uses calendar classifications and does not prove a specific business was closed.
- Day-ahead price in EUR/MWh is a wholesale market measure, not a final small-business electricity bill or tariff.
- Additional analyses could adjust for hour-of-day, season, solar generation, and other confounding factors.

## Reproduction and code locations

- `ingestion/open_meteo/lambda_open_meteo_zurich.py`
- `ingestion/holidays/lambda_nager_date_zurich.py`
- `transformation/glue/etl_open_meteo_nager_date_to_silver.py`
- `warehouse/silver_tables/register_silver_open_meteo_weather.sql`
- `warehouse/silver_tables/register_silver_nager_date_holidays.sql`
- `warehouse/facts/create_fact_weather_hourly.sql`
- `warehouse/dimensions/create_dim_holiday.sql`
- `warehouse/marts/create_mart_weather_holiday_prices.sql`
- `analysis/rq1_holiday_vs_weekday.sql`
- `analysis/rq2_price_weather_correlations.sql`
- `validation/check_weather_holidays_mart.sql`

Execute SQL scripts **one statement at a time** in Athena after prerequisites are met. Keep credentials and raw historical datasets in AWS S3, **not** in GitHub. Existing shared Energy-Charts resources should not be overwritten.
