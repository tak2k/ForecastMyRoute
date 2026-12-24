import concurrent.futures, datetime, json, time, urllib.request
I = "https://mesonet.agron.iastate.edu/"
def get(url, timeout=12):
    t = time.time()
    try:
        with urllib.request.urlopen(url, timeout=timeout) as r:
            d = r.read(); return round(time.time() - t, 2), r.status, r.headers.get("Content-Type"), len(d), r.headers.get("X-Cache") or r.headers.get("Age")
    except Exception as e:
        return round(time.time() - t, 2), repr(e)[:80]
valid = datetime.datetime.strptime(json.loads(urllib.request.urlopen(I + "data/gis/images/4326/USCOMP/n0q_0.json").read())["meta"]["valid"], "%Y-%m-%dT%H:%M:%SZ")
ts = [valid - datetime.timedelta(minutes=10 * k) for k in range(4)]
xy = [(68, 104), (69, 104), (68, 105), (69, 105)]
box = "-9400000,3300000,-8900000,4000000"
def wms(base, layer, extra, w=700, h=980):
    return f"{base}SERVICE=WMS&VERSION=1.1.1&REQUEST=GetMap&LAYERS={layer}&STYLES=&SRS=EPSG:3857&BBOX={box}&WIDTH={w}&HEIGHT={h}&FORMAT=image/png&TRANSPARENT=true{extra}"
N = "https://opengeo.ncep.noaa.gov/geoserver/conus/conus_bref_qcd/ows?"
groups = {
 "ridge tiles": [f"{I}cache/tile.py/1.0.0/ridge::USCOMP-N0Q-{t:%Y%m%d%H%M}/8/{x}/{y}.png" for t in ts[:2] for x, y in xy],
 "named tiles": [f"{I}cache/tile.py/1.0.0/nexrad-n0q-900913{m}/8/{x}/{y}.png" for m in ("", "-m10m") for x, y in xy],
 "iem wms-t": [wms(I + "cgi-bin/wms/nexrad/n0q-t.cgi?", "nexrad-n0q-wmst", f"&TIME={t:%Y-%m-%dT%H:%M:00Z}") for t in ts],
 "iem wms": [wms(I + "cgi-bin/wms/nexrad/n0q.cgi?", l, "") for l in ("nexrad-n0q-900913", "nexrad-n0q-900913-m10m")],
 "noaa wms": [wms(N, "conus_bref_qcd", "")] + [wms(N, "conus_bref_qcd", f"&TIME={t:%Y-%m-%dT%H:%M:00.000Z}") for t in ts[1:]],
}
def run(item):
    name, urls = item
    t = time.time()
    with concurrent.futures.ThreadPoolExecutor(4) as p: r = list(p.map(get, urls))
    return name, round(time.time() - t, 2), r
for item in groups.items():
    print(run(item), flush=True)
try:
    c = urllib.request.urlopen(N + "service=WMS&version=1.3.0&request=GetCapabilities", timeout=15).read().decode()
    i = c.find('name="time"'); print("NOAA times", c[i:i+100], "...", c[c.find("</Dimension>", i)-130:c.find("</Dimension>", i)], flush=True)
except Exception as e: print("caps", e)
