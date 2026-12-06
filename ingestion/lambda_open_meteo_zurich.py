"""Historical Zurich weather ingestion into the project S3 Bronze layer.
AWS Lambda handler: lambda_function.lambda_handler (paste file into Lambda as lambda_function.py).
"""
from datetime import date
from urllib.parse import urlencode
from urllib.request import urlopen
import json
import boto3

BUCKET = "power-market-data-lake"
API_BASE_URL = "https://archive-api.open-meteo.com/v1/archive"
LATITUDE = 47.3769
LONGITUDE = 8.5417
HOURLY_VARIABLES = [
    "temperature_2m",
    "shortwave_radiation",
    "precipitation",
    "cloud_cover",
]
s3 = boto3.client("s3")


def lambda_handler(event, context):
    start_value = event.get("start")
    end_value = event.get("end")
    if not start_value or not end_value:
        raise ValueError("Bitte start und end im Format YYYY-MM-DD angeben.")

    start = date.fromisoformat(start_value)
    end = date.fromisoformat(end_value)
    if end < start:
        raise ValueError("Enddatum liegt vor Startdatum.")
    if (end - start).days > 731:
        raise ValueError("Bitte maximal zwei Jahre pro Aufruf abrufen.")

    params = {
        "latitude": LATITUDE,
        "longitude": LONGITUDE,
        "start_date": start.isoformat(),
        "end_date": end.isoformat(),
        "hourly": ",".join(HOURLY_VARIABLES),
        "models": "era5",
        "timezone": "Europe/Zurich",
        "timeformat": "unixtime",
    }
    url = f"{API_BASE_URL}?{urlencode(params)}"
    with urlopen(url, timeout=35) as response:
        raw_json = response.read()
    data = json.loads(raw_json)
    hourly_data = data.get("hourly", {})
    timestamps = hourly_data.get("time", [])
    if not timestamps:
        raise ValueError("Keine stuendlichen Wetterdaten erhalten.")
    for variable in HOURLY_VARIABLES:
        values = hourly_data.get(variable)
        if not isinstance(values, list) or len(values) != len(timestamps):
            raise ValueError(f"Fehlende oder unvollstaendige Daten: {variable}")

    period = f"{start.isoformat()}_to_{end.isoformat()}"
    key = f"bronze/open_meteo/weather_zh_{period}.json"
    s3.put_object(
        Bucket=BUCKET,
        Key=key,
        Body=raw_json,
        ContentType="application/json",
    )
    return {
        "status": "success",
        "s3_uri": f"s3://{BUCKET}/{key}",
        "hours": len(timestamps),
        "bytes": len(raw_json),
    }
