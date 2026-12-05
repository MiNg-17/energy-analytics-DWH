# Dana's GitHub contribution – upload guide

This folder contains only **new** files prepared to complement the existing public GitHub project `MiNg-17/energy-analytics-DWH`. The existing README and Michael's ingestion, Glue, warehouse and workflow files should remain unchanged until the team reviews them.

## Proposed repository paths

```
ingestion/lambda_open_meteo_zurich.py
ingestion/lambda_nager_date_zurich.py
transformation/glue/etl_open_meteo_nager_date_to_silver.py
warehouse/silver_tables/register_silver_open_meteo_weather.sql
warehouse/silver_tables/register_silver_nager_date_holidays.sql
warehouse/facts/create_fact_weather_hourly.sql
warehouse/dimensions/create_dim_holiday.sql
warehouse/marts/create_mart_weather_holiday_prices.sql
analysis/rq1_holiday_vs_weekday.sql
analysis/rq2_price_weather_correlations.sql
validation/check_weather_holidays_mart.sql
documentation/dana_sources_and_results.md
```

The scripts reflect the Lambda, Glue and Athena SQL logic that Dana ran and reported successful in the HSLU AWS account as of 2026-12-05. They have not been independently executed in this local ZIP package. Avoid uploading an entire `ingestion/` or `warehouse/` replacement that would erase existing work; add only these new files.

## GitHub workflow options

**Browser:** open `https://github.com/MiNg-17/energy-analytics-DWH`, sign in with an account that has write access, use `Add file > Upload files` in the appropriate folder, and commit changes. Depending on browser support, you may need to upload files folder by folder. Confirm the new file names do not already exist before committing.

**Git (if already familiar):** clone or pull the main repository, copy only the listed files into corresponding folders, create a new branch, commit and open a pull request for Michael to review.

Commit suggestion: `Add Zurich weather and public-holiday pipelines, SQL and validation`.

## Scope

The Bronze-to-Gold implementation is finished and verified by the recorded Athena counts. The component does not yet have independent Step Functions/EventBridge scheduling, Tableau workbook, or a recovery/update pipeline for rerunning Athena CTAS outputs.

**Do not commit** AWS keys, SSO session tokens, passwords, raw S3 datasets, or Athena results containing sensitive information.
