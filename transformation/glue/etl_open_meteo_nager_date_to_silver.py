"""Glue Spark ETL for Zurich weather and public holiday historical data (2024-2025)."""
import sys
from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import functions as F

args = getResolvedOptions(sys.argv, ["JOB_NAME"])
glue_context = GlueContext(SparkContext.getOrCreate())
spark = glue_context.spark_session
spark.conf.set("spark.sql.session.timeZone", "UTC")
job = Job(glue_context)
job.init(args["JOB_NAME"], args)

BUCKET = "s3://power-market-data-lake"
WEATHER_BRONZE = f"{BUCKET}/bronze/open_meteo/weather_zh_*.json"
HOLIDAY_BRONZE = f"{BUCKET}/bronze/nager_date/public_holidays_ch_*.json"
WEATHER_SILVER = f"{BUCKET}/silver/open_meteo/weather_hourly/"
HOLIDAY_SILVER = f"{BUCKET}/silver/nager_date/zurich_public_holidays/"

weather_raw = spark.read.option("multiLine", "true").json(WEATHER_BRONZE)
weather = (
    weather_raw
    .select(F.explode(F.arrays_zip(
        F.col("hourly.time"),
        F.col("hourly.temperature_2m"),
        F.col("hourly.shortwave_radiation"),
        F.col("hourly.precipitation"),
        F.col("hourly.cloud_cover"),
    )).alias("observation"))
    .select(
        F.col("observation.time").cast("long").alias("unix_time"),
        F.col("observation.temperature_2m").cast("double").alias("temperature_2m"),
        F.col("observation.shortwave_radiation").cast("double").alias("shortwave_radiation"),
        F.col("observation.precipitation").cast("double").alias("precipitation"),
        F.col("observation.cloud_cover").cast("double").alias("cloud_cover"),
    )
    .withColumn("timestamp_utc", F.timestamp_seconds("unix_time"))
    .withColumn("timestamp_zurich", F.from_utc_timestamp("timestamp_utc", "Europe/Zurich"))
    .withColumn("local_date", F.to_date("timestamp_zurich"))
    .withColumn("local_hour", F.hour("timestamp_zurich"))
    .withColumn("time_key", F.floor(F.col("unix_time") / 3600).cast("long"))
    .withColumn("location_id", F.lit("ZH"))
    .select(
        "time_key", "timestamp_utc", "local_date", "local_hour", "location_id",
        "temperature_2m", "shortwave_radiation", "precipitation", "cloud_cover"
    )
)

weather_count = weather.count()
unique_hours = weather.select("time_key").distinct().count()
print(f"Wetterdaten insgesamt: {weather_count}")
print(f"Eindeutige Stunden: {unique_hours}")
if weather_count != 17544:
    raise ValueError(f"Erwartet 17544 Wetterstunden, gefunden {weather_count}")
if unique_hours != weather_count:
    raise ValueError("Doppelte Wetter-Zeitstempel gefunden")
missing_weather = weather.filter(
    F.col("time_key").isNull()
    | F.col("temperature_2m").isNull()
    | F.col("shortwave_radiation").isNull()
).count()
print(f"Fehlende zentrale Wetterwerte: {missing_weather}")
if missing_weather > 0:
    raise ValueError("Fehlende zentrale Wetterwerte gefunden")
weather.write.mode("overwrite").parquet(WEATHER_SILVER)
print("Wetterdaten erfolgreich in Silver gespeichert")

holidays_raw = spark.read.option("multiLine", "true").json(HOLIDAY_BRONZE)
holidays = (
    holidays_raw
    .filter(F.array_contains(F.col("types"), "Public"))
    .filter(
        F.coalesce(F.col("global"), F.lit(False))
        | F.coalesce(F.array_contains(F.col("counties"), "CH-ZH"), F.lit(False))
    )
    .select(
        F.to_date("date").alias("holiday_date"),
        F.col("localName").alias("holiday_name_local"),
        F.col("name").alias("holiday_name_english"),
        F.lit("CH-ZH").alias("canton_code"),
        F.lit(True).alias("is_public_holiday"),
    )
    .dropDuplicates(["holiday_date"])
)
holiday_count = holidays.count()
print(f"Zuercher Feiertage insgesamt: {holiday_count}")
if holiday_count != 18:
    raise ValueError(f"Erwartet 18 Feiertage, gefunden {holiday_count}")
holidays.coalesce(1).write.mode("overwrite").parquet(HOLIDAY_SILVER)
print("Feiertage erfolgreich in Silver gespeichert")
job.commit()
print("Silver ETL erfolgreich abgeschlossen")
