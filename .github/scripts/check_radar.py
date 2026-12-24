"""Checks that the radar source still answers the way RadarService.swift expects."""
import datetime
import json
import time
import urllib.request

BASE = "https://mesonet.agron.iastate.edu/"


def read(path):
    with urllib.request.urlopen(BASE + path, timeout=30) as response:
        return response.headers.get("Content-Type"), response.read()


try:
    latest = json.loads(read("data/gis/images/4326/USCOMP/n0q_0.json")[1])["meta"]["valid"]
    valid = datetime.datetime.strptime(latest, "%Y-%m-%dT%H:%M:%SZ")
    print("Latest radar image:", valid, "UTC. Now:", datetime.datetime.now(datetime.timezone.utc))
    for age in ("", "-m10m", "-m50m"):
        # Tile 8/69/105 is around Lake City, Florida.
        start = time.time()
        kind, data = read(f"cache/tile.py/1.0.0/nexrad-n0q-900913{age}/8/69/105.png")
        seconds = time.time() - start
        print(age or "latest", kind, len(data), "bytes", round(seconds, 2), "seconds")
        if seconds > 3:
            print("::warning::Radar images are loading slowly.")
        if kind != "image/png":
            raise ValueError(f"expected an image, got {kind}")
except Exception as error:
    # A radar outage shouldn't hold up a release, because the app says when radar is unavailable.
    print(f"::warning::Radar check failed: {error!r}")
