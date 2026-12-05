"""Historical Swiss public holiday ingestion, with Zurich canton validation.
AWS Lambda handler: lambda_function.lambda_handler (paste file into Lambda as lambda_function.py).
"""
import json
from urllib.request import Request, urlopen
from urllib.error import HTTPError
import boto3

BUCKET = "power-market-data-lake"
S3_PREFIX = "bronze/nager_date"
API_BASE_URL = "https://date.nager.at/api/v3/PublicHolidays"
COUNTRY_CODE = "CH"
CANTON_CODE = "CH-ZH"
YEARS = [2024, 2025]
s3 = boto3.client("s3")


def is_zurich_public_holiday(holiday):
    holiday_types = holiday.get("types") or []
    if "Public" not in holiday_types:
        return False
    if holiday.get("global") is True:
        return True
    counties = holiday.get("counties") or []
    return CANTON_CODE in counties


def lambda_handler(event, context):
    results = []
    for year in YEARS:
        url = f"{API_BASE_URL}/{year}/{COUNTRY_CODE}"
        request = Request(url, headers={
            "User-Agent": "HSLU-Energy-Analytics/1.0",
            "Accept": "application/json",
        })
        try:
            with urlopen(request, timeout=20) as response:
                raw_json = response.read()
        except HTTPError as error:
            details = error.read().decode("utf-8", errors="replace")
            raise RuntimeError(
                f"Nager.Date API Fehler fuer {year}: HTTP {error.code} - {details[:500]}"
            ) from error
        holidays = json.loads(raw_json)
        if not isinstance(holidays, list) or not holidays:
            raise ValueError(f"Keine Feiertagsdaten fuer {year} erhalten.")
        zurich_holidays = [h for h in holidays if is_zurich_public_holiday(h)]
        if not zurich_holidays:
            raise ValueError(f"Keine Zuercher Feiertage fuer {year} gefunden.")
        key = f"{S3_PREFIX}/public_holidays_ch_{year}.json"
        s3.put_object(Bucket=BUCKET, Key=key, Body=raw_json,
                      ContentType="application/json")
        results.append({
            "year": year,
            "status": "success",
            "zurich_public_holidays": len(zurich_holidays),
            "s3_uri": f"s3://{BUCKET}/{key}",
            "bytes": len(raw_json),
        })
    return {
        "status": "success",
        "country": COUNTRY_CODE,
        "canton": CANTON_CODE,
        "results": results,
    }
