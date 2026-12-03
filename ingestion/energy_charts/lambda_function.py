from datetime import date, datetime, timedelta
from urllib.parse import urlencode
from urllib.request import urlopen
from zoneinfo import ZoneInfo

import boto3

BUCKET = "power-market-data-lake"
API_BASE_URL = "https://api.energy-charts.info/v2"

DATASETS = {
    "price": {
        "filters": {"bzn": "CH"},
        "filename": "prices",
    },
    "public_power": {
        "filters": {"country": "ch"},
        "filename": "public_power",
    },
}

s3 = boto3.client("s3")


def lambda_handler(event, context):
    if event.get("action") == "previous_month":
        scheduled_time = datetime.fromisoformat(
            event["scheduled_time"].replace("Z", "+00:00")
        )
        local_date = scheduled_time.astimezone(ZoneInfo("Europe/Zurich")).date()
        last_day = local_date.replace(day=1) - timedelta(days=1)
        first_day = last_day.replace(day=1)

        return {
            "months": [
                {
                    "start_date": first_day.isoformat(),
                    "end_date": last_day.isoformat(),
                }
            ]
        }

    dataset = event.get("dataset", "price")
    if dataset not in DATASETS:
        raise ValueError("dataset muss 'price' oder 'public_power' sein.")

    start_value = event.get("start") or event.get("date")
    if not start_value:
        raise ValueError("Gib 'date' oder 'start' im Format YYYY-MM-DD an.")

    start = date.fromisoformat(start_value)
    end = date.fromisoformat(event.get("end") or start.isoformat())

    if end < start:
        raise ValueError("end muss am oder nach start liegen.")

    period = start.isoformat() if start == end else f"{start}_to_{end}"
    config = DATASETS[dataset]

    params = urlencode({
        **config["filters"],
        "start": start.isoformat(),
        "end": end.isoformat(),
    })
    url = f"{API_BASE_URL}/{dataset}?{params}"

    with urlopen(url, timeout=15) as response:
        raw_json = response.read()

    key = f"bronze/energy_charts/{config['filename']}_v2_ch_{period}.json"
    s3.put_object(
        Bucket=BUCKET,
        Key=key,
        Body=raw_json,
        ContentType="application/json",
    )

    return {
        "s3_uri": f"s3://{BUCKET}/{key}",
        "bytes": len(raw_json),
    }
