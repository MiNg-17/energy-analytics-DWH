import sys
from datetime import date, timedelta

from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import functions as F

args = getResolvedOptions(sys.argv, ["JOB_NAME", "start_date", "end_date"])
glue_context = GlueContext(SparkContext.getOrCreate())
spark = glue_context.spark_session
spark.conf.set("spark.sql.session.timeZone", "UTC")

job = Job(glue_context)
job.init(args["JOB_NAME"], args)

start_date = date.fromisoformat(args["start_date"])
end_date = date.fromisoformat(args["end_date"])
period = f"{start_date}_to_{end_date}"

bucket = "s3://power-market-data-lake"
bronze_path = f"{bucket}/bronze/energy_charts"
silver_path = f"{bucket}/silver/energy_charts"


def read_intervals(filename):
    return (
        spark.read.option("multiLine", "true")
        .json(f"{bronze_path}/{filename}")
        .select(
            F.upper("country").alias("country"),
            F.col("interval_minutes").cast("int").alias("interval_minutes"),
            F.explode("data").alias("interval"),
        )
        # Das Datum aus dem API-Zeitstempel ist der Zürcher Liefertag.
        .withColumn("delivery_date", F.substring("interval.timestamp", 1, 10))
        .withColumn("timestamp_utc", F.to_timestamp("interval.timestamp"))
    )


prices = read_intervals(f"prices_v2_ch_{period}.json").select(
    "country",
    "timestamp_utc",
    "interval_minutes",
    "delivery_date",
    F.col("interval.values.day_ahead_price")
    .cast("decimal(12,2)")
    .alias("price_eur_mwh"),
)

generation = read_intervals(f"public_power_v2_ch_{period}.json").select(
    "country",
    "timestamp_utc",
    "interval_minutes",
    "delivery_date",
    F.col("interval.values.solar").cast("double").alias("solar_mw"),
)


def write_daily_partitions(dataframe, dataset):
    dataframe = dataframe.cache()
    try:
        available_days = {
            row["delivery_date"]
            for row in dataframe.select("delivery_date").distinct().collect()
        }
        expected_days = [
            (start_date + timedelta(days=offset)).isoformat()
            for offset in range((end_date - start_date).days + 1)
        ]
        missing_days = sorted(set(expected_days) - available_days)
        if missing_days:
            raise ValueError(f"{dataset}: Fehlende Liefertage: {missing_days}")

        for day in expected_days:
            (
                dataframe.filter(F.col("delivery_date") == day)
                .drop("delivery_date")
                .coalesce(1)
                .write.mode("overwrite")
                .parquet(f"{silver_path}/{dataset}/delivery_date={day}/")
            )
    finally:
        dataframe.unpersist()


write_daily_partitions(prices, "prices")
write_daily_partitions(generation, "generation")

job.commit()
