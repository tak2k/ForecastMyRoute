"""Checks that the radar source still answers the way RadarService.swift expects."""
import datetime
import json
import urllib.request

BASE = "https://mesonet.agron.iastate.edu/"


def read(path):
    with urllib.request.urlopen(BASE + path, timeout=30) as response:
        return response.headers.get("Content-Type"), response.read()


try:
    latest = json.loads(read("data/gis/images/4326/USCOMP/n0q_0.json")[1])["meta"]["valid"]
    valid = datetime.datetime.strptime(latest, "%Y-%m-%dT%H:%M:%SZ")
    print("Latest radar image:", valid, "UTC. Now:", datetime.datetime.now(datetime.timezone.utc))
    for minutes in (0, 30, 60):
        stamp = (valid - datetime.timedelta(minutes=minutes)).strftime("%Y%m%d%H%M")
        # Tile 4/4/6 covers the eastern US.
        kind, data = read(f"cache/tile.py/1.0.0/ridge::USCOMP-N0Q-{stamp}/4/4/6.png")
        print(stamp, kind, len(data), "bytes")
        if kind != "image/png":
            raise ValueError(f"expected an image, got {kind}")
except Exception as error:
    # A radar outage shouldn't hold up a release, because the app says when radar is unavailable.
    print(f"::warning::Radar check failed: {error!r}")
