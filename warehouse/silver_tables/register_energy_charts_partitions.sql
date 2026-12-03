-- Run after the Glue job has written the Silver data.
-- Execute each statement separately in Athena.

MSCK REPAIR TABLE energy_lake.silver_energy_charts_prices;

MSCK REPAIR TABLE energy_lake.silver_energy_charts_generation;
