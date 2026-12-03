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
- **Tableau:** Intended analysis and visualisation interface.

AWS configuration is documented in
[infrastructure/aws_configuration.md](infrastructure/aws_configuration.md).

## Repository Structure

| Directory | Contents |
|---|---|
| ingestion/ | Lambda ingestion scripts |
| transformation/glue/ | Glue transformation scripts |
| warehouse/ | Database definitions, table definitions and loading SQL |
| orchestration/step_functions/ | Workflow definitions |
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

TODO: Add dependencies from the remaining source scripts and record
the tested versions.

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

The analysis period contains 17,544 expected hours per dataset.
Monthly counts account for Zurich daylight-saving transitions.

Complete hourly coverage does not establish uniqueness; both checks
must be assessed separately.

## Tableau and Business Scenarios

Tableau is intended to provide price-pattern analysis, weather and
solar comparisons, and workshop cost scenarios.

Business assumptions must specify consumption, batch duration,
opening hours, site power limits and tariffs.

TODO: Add the workbook, Athena connection instructions and the final
scenario-calculation details.

## Reprocessing and Limitations

- Repeating an identical request writes to the same Bronze object key.
- Glue replaces the requested daily Silver partitions.
- Gold loads add missing keys but retain existing values.
- Historical source corrections require a separate update procedure.
- Current Energy-Charts Gold loads select 60-minute observations.
- External Parquet tables do not enforce primary or foreign keys.
- Workshop consumption and tariffs are modelling assumptions.
- Cost comparisons cover energy charges rather than complete bills.

TODO: Complete documentation for the other source pipelines.

## Credentials

Do not commit passwords, AWS access keys, tokens or secret values.

The historical datasets remain in S3 and do not need to be uploaded
to this repository.
