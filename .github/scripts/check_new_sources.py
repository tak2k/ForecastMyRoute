"""Checks that the Weather Service forecast and AirNow still answer the way the app expects."""
import datetime
import json
import time
import urllib.request


def read(url):
    request = urllib.request.Request(url, headers={"User-Agent": "SkylineForecast/1.0 (build check)", "Accept": "*/*"})
    with urllib.request.urlopen(request, timeout=20) as response:
        return response.read()


def check_weather_service():
    # Lake City, Florida.
    point = json.loads(read("https://api.weather.gov/points/30.1897,-82.6393"))
    periods = json.loads(read(point["properties"]["forecastHourly"]))["properties"]["periods"]
    first = periods[0]
    for name in ("startTime", "temperature", "temperatureUnit", "probabilityOfPrecipitation"):
        first[name]
    print("Weather Service:", len(periods), "hours, first:", {k: first[k] for k in
          ("startTime", "temperature", "temperatureUnit", "probabilityOfPrecipitation")})
    if first["temperatureUnit"] not in ("F", "C") or len(periods) < 100:
        raise ValueError("unexpected forecast")


def check_air_now():
    url = "https://s3-us-west-1.amazonaws.com/files.airnowtech.org/airnow/today/reportingarea.dat"
    rows = [line.split("|") for line in read(url).decode("latin-1").splitlines()]
    current = [row for row in rows if len(row) >= 17 and row[5] == "O" and row[6] == "Y"]
    print("AirNow:", len(current), "areas, zones:", sorted({row[3] for row in current}), "now:",
          datetime.datetime.now(datetime.timezone.utc))
    if len(current) < 200:
        raise ValueError("too few areas")


for check in (check_weather_service, check_air_now):
    start = time.time()
    try:
        check()
        print("Took", round(time.time() - start, 2), "seconds")
    except Exception as error:
        # An outage shouldn't hold up a release, because the app says when these are unavailable.
        print(f"::warning::{check.__name__} failed: {error!r}")
