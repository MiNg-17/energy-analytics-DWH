# Swiss Energy Analytics

An AWS data lake and dimensional analytical platform for Swiss electricity
price analysis and load-shifting scenarios for a fictional joinery
workshop in Zurich.

## Objectives

The project investigates:

1. Electricity price patterns by hour, weekday, season and Zurich holidays.
2. Relationships between prices, Swiss solar generation and Zurich weather.
3. Feasible production schedules and potential energy-cost savings under
   different tariff scenarios.

The core analytical period covers 2024 and 2025.

## Team

- Michael Nguyen
- Dana Srdic
- Henrik Szent-Ivany

Lucerne University of Applied Sciences and Arts — HSLU  
Data Warehouse and Data Lake

## Data Sources

| Source | Purpose |
|---|---|
| Energy-Charts | Swiss day-ahead prices and national solar generation |
| Open-Meteo | Historical weather for Zurich |
| Nager.Date | Public holidays |
| European Central Bank | CHF-per-EUR reference rates |
| Business profile | Assumed consumption, constraints and tariffs |

## Architecture

- **S3 Bronze:** Original responses and modelling inputs.
- **S3 Silver:** Standardised datasets.
- **S3 Gold:** Analytical facts and dimensions.
- **Lambda:** Source acquisition.
- **Glue:** Data transformation.
- **Glue Data Catalog:** Table metadata.
- **Athena:** SQL access, validation and Gold loading.
- **Step Functions:** Workflow orchestration.
- **EventBridge Scheduler:** Recurring execution.
- **IAM:** Service permissions.
- **Tableau:** Analysis and visualisation.

AWS configuration is documented in
[infrastructure/aws_configuration.md](infrastructure/aws_configuration.md).

## Repository Structure

| Directory | Contents |
|---|---|
| analysis/ | Athena queries for the research questions |
| documentation/ | Source documentation and validation results |
| ingestion/ | Lambda ingestion scripts |
| transformation/glue/ | Glue transformation scripts |
| warehouse/ | Database definitions, table definitions and loading SQL |
| orchestration/step_functions/ | Step Functions workflow definitions |
| validation/ | Data-quality SQL queries |
| infrastructure/ | AWS configuration documentation |

TODO: Add the final business-input files and Tableau workbook.

## Prerequisites

- An AWS account with the required service permissions.
- Configured S3 storage and IAM execution roles.
- Deployed Lambda functions and Glue jobs.
- An Athena workgroup with query-result storage.
- Created Catalog databases and tables.
- Access to the source APIs.

Project-specific resource names and ARNs must be adapted when deploying
to another AWS account.

## Python Dependencies

Dependencies for local ingestion execution are listed in
`requirements.txt`.

Install them with:

```bash
python -m pip install -r requirements.txt
```

AWS Lambda provides boto3 in its managed Python runtime.

The transformation script runs in AWS Glue, which provides awsglue
and pyspark. Installing requirements.txt alone does not create a
local Glue environment.

The Open-Meteo and Nager.Date Lambda functions only need boto3 and the
Python standard library.

TODO: Add dependencies of the ECB and ewz scripts.

## Initial Setup

For the Energy-Charts pipeline:

1. Configure S3 storage and IAM roles.
2. Deploy the Lambda and Glue scripts.
3. Execute warehouse/create_databases.sql in Athena.
4. Execute the Silver table definitions in warehouse/silver_tables/.
5. Execute warehouse/dimensions/create_dim_time.sql.
6. Execute the Gold fact table definitions in warehouse/facts/.
7. Execute warehouse/dimensions/load_dim_time.sql.
8. Create the state machines from orchestration/step_functions/.
9. Start a test execution and run the validation queries.

Execute SQL statements individually in Athena.

External table definitions register schemas and storage locations.
They do not populate the tables.

## Running Energy-Charts

State machine:

power-market-energy-charts-backfill

For a historical monthly run, use:

```json
{
  "months": [
    {
      "start_date": "2024-01-01",
      "end_date": "2024-01-31"
    }
  ]
}
```

Additional months can be added to the array.

The workflow retrieves prices and generation, runs Glue, registers
Silver partitions and loads missing Gold fact keys.

Months are processed sequentially. Avoid overlapping executions
that use the same Glue job.

### Monthly Schedule

- Expression: cron(0 10 3 * ? *)
- Time zone: Europe/Zurich
- Execution: Third day of each month at 10:00
- Processing period: Previous complete calendar month

Scheduler input:

```json
{
  "scheduled_time": "<aws.scheduler.scheduled-time>"
}
```

## Running Weather and Holidays

State machine:

power-market-weather-holidays-pipeline

Definition: orchestration/step_functions/power-market-weather-holidays-pipeline.asl.json

Manual execution input:

```json
{}
```

The workflow runs four steps in sequence:

1. Retrieve Zurich weather for January 2024 from Open-Meteo.
2. Retrieve the weather for February 2024 to December 2025.
3. Retrieve the Swiss public holidays for 2024 and 2025 from Nager.Date.
4. Run the Glue job power-market-weather-holidays-to-silver.

The periods are fixed in the workflow and in the holiday function.
The workflow has no schedule and does not load the Gold layer.

Before the first Gold load, dim_time and fact_price_hourly must contain
the analysis period. Then execute these files once in Athena, in this order:

1. warehouse/silver_tables/register_silver_open_meteo_weather.sql
2. warehouse/silver_tables/register_silver_nager_date_holidays.sql
3. warehouse/facts/create_fact_weather_hourly.sql
4. warehouse/dimensions/create_dim_holiday.sql
5. warehouse/marts/create_mart_weather_holiday_prices.sql

Files 3 to 5 use CREATE TABLE AS. They fail if the table already exists.
To rebuild a table, drop it and delete its S3 files first.

Sources, transformation rules and results are described in
[documentation/dana_sources_and_results.md](documentation/dana_sources_and_results.md).

## Shared Time Dimension

State machine:

power-market-refresh-dim-time

Manual execution input:

```json
{}
```

The workflow adds missing UTC hours from 2024-01-01 through the end
of the current Zurich calendar day.

The time_key represents the number of hours since
1970-01-01 at 00:00 UTC. Zurich calendar attributes support local reporting.

Scheduling details are documented in infrastructure/aws_configuration.md.

## Validation

Run the queries in validation/ through Athena.

| File | Expected result |
|---|---|
| check_energy_charts_completeness.sql | 24 months with zero missing price and solar hours |
| check_gold_duplicate_keys.sql | Zero duplicate-key rows |
| check_weather_holidays_mart.sql | 17,544 unique hours, 18 holidays and no missing values |
| monitor_monthly_drift.sql | No missing hours in 2024 and 2025; drift flags need a review |

The analysis period contains 17,544 expected hours per dataset.
Monthly counts account for Zurich daylight-saving transitions.

Complete hourly coverage does not establish uniqueness; both checks
must be assessed separately.

## Tableau and Business Scenarios

The dashboards are published on Tableau Public. They use data extracts,
so viewers need no AWS access.

| Dashboard | Data |
|---|---|
| [Swiss Electricity Market Overview](https://public.tableau.com/views/SwissElectricityMarketOverview/SwissElectricityMarketOverview) | Gold facts and dim_time |
| [Weather and Holidays](https://public.tableau.com/app/profile/dana.srdic/viz/TableauPackagedWorkbook_17970330579800/Dashboard1) | mart_weather_holiday_prices |
| [Production Planner](https://public.tableau.com/app/profile/henrik.szent.ivany/viz/Schreinerei-Tarifwahl/Dashboard1) | Export of hourly planning data |

### Connecting Tableau to Athena

1. Install the Amazon Athena JDBC driver for Tableau Desktop.
2. Select Connect > To a Server > Amazon Athena.
3. Enter the connection details:

| Field | Value |
|---|---|
| Server | athena.us-east-1.amazonaws.com |
| Port | 443 |
| S3 staging directory | s3://power-market-data-lake/athena-results/ |
| Credentials | Temporary AWS credentials, including the session token |

4. Select the catalog AwsDataCatalog and the database energy_gold.
5. Create an extract before publishing to Tableau Public.

Temporary credentials expire and must be renewed. Refresh the extracts
manually after new data has been loaded.

Business assumptions must specify consumption, batch duration,
opening hours, site power limits and tariffs.

TODO: Add the workbooks and the final scenario-calculation details.

## Reprocessing and Limitations

- Repeating an identical request writes to the same Bronze object key.
- Glue replaces the requested daily Silver partitions.
- Gold loads add missing keys but retain existing values.
- Historical source corrections require a separate update procedure.
- Gold prices are hourly. Four 15-minute prices are averaged, and
  incomplete hours are not loaded.
- The solar load selects 60-minute observations.
- Facts are only loaded for hours that exist in dim_time, so its daily
  workflow must run before the monthly load.
- External Parquet tables do not enforce primary or foreign keys.
- Workshop consumption and tariffs are modelling assumptions.
- Cost comparisons cover energy charges rather than complete bills.

TODO: Document the ECB and ewz pipeline.

## Credentials

Do not commit passwords, AWS access keys, tokens or secret values.

The historical datasets remain in S3 and do not need to be uploaded
to this repository.
