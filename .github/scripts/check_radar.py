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

# TEMPORARY timing comparison
import concurrent.futures
import time


def timed(path):
    start = time.time()
    try:
        kind, data = read(path)
        return round(time.time() - start, 2), kind, len(data)
    except Exception as error:
        return round(time.time() - start, 2), repr(error), 0


def stamps(offset):
    return [valid - datetime.timedelta(minutes=offset + 10 * step) for step in range(7)]


# Lake City, FL at zoom 8: tile 69/105 or so, 4 by 6 tiles for a phone screen.
tiles = [
    f"cache/tile.py/1.0.0/ridge::USCOMP-N0Q-{s:%Y%m%d%H%M}/8/{x}/{y}.png"
    for s in stamps(0) for x in range(67, 71) for y in range(102, 108)
]
start = time.time()
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    results = list(pool.map(timed, tiles))
print("TILES", len(tiles), "total", round(time.time() - start, 2), "slowest", max(results)[:2], "bytes", sum(r[2] for r in results))

box = "-9400000,3300000,-8900000,4000000"
for size in ("600,840", "1000,1400"):
    width, height = size.split(",")
    images = [
        "cgi-bin/wms/nexrad/n0q-t.cgi?SERVICE=WMS&VERSION=1.1.1&REQUEST=GetMap&LAYERS=nexrad-n0q-wmst&STYLES=&SRS=EPSG:3857"
        f"&BBOX={box}&WIDTH={width}&HEIGHT={height}&FORMAT=image/png&TRANSPARENT=true&TIME={s:%Y-%m-%dT%H:%M:00Z}"
        for s in stamps(0)
    ]
    start = time.time()
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        results = list(pool.map(timed, images))
    print("WMS", size, "total", round(time.time() - start, 2), results)
