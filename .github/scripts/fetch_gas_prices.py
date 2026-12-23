"""Saves EIA's weekly average pump prices as the small JSON file the app downloads."""
import datetime
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.eia.gov/v2/petroleum/pri/gnd/data/"
GRADES = {"EPMR": "regular", "EPMM": "midgrade", "EPMP": "premium", "EPD2D": "diesel"}
REGIONS = ["R1X", "R1Y", "R1Z", "R20", "R30", "R40", "R50"]
STATES = ["SCA", "SCO", "SFL", "SMA", "SMN", "SNY", "SOH", "STX", "SWA"]

key = os.environ.get("EIA_API_KEY", "").strip()
if not key:
    sys.exit("::error::Add the free EIA key as a repository secret named EIA_API_KEY.")

start = datetime.date.today() - datetime.timedelta(days=28)
query = [("api_key", key), ("frequency", "weekly"), ("data[0]", "value"), ("start", str(start)), ("length", "5000")]
query += [("facets[process][]", "PTE")]
query += [("facets[product][]", product) for product in GRADES]
query += [("facets[duoarea][]", area) for area in REGIONS + STATES]
try:
    with urllib.request.urlopen(API + "?" + urllib.parse.urlencode(query), timeout=60) as response:
        rows = json.load(response)["response"]["data"]
except urllib.error.HTTPError as error:
    sys.exit(f"::error::EIA answered with HTTP {error.code}. Check that EIA_API_KEY is right.")
if not rows:
    sys.exit("::error::EIA returned no prices for the last four weeks.")

week = max(row["period"] for row in rows)
prices = {}
for row in rows:
    if row["period"] == week and row["value"] is not None:
        prices.setdefault(row["duoarea"], {})[GRADES[row["product"]]] = round(float(row["value"]), 3)

problems = []
for area in REGIONS + STATES:
    # EIA publishes state diesel prices for California only; the app uses the region for the rest.
    wanted = set(GRADES.values()) if area in REGIONS + ["SCA"] else {"regular", "midgrade", "premium"}
    missing = wanted - set(prices.get(area, {}))
    if missing:
        problems.append(f"{area} is missing {', '.join(sorted(missing))}")
if any(not 1 < price < 15 for area in prices.values() for price in area.values()):
    problems.append("a price is outside $1 to $15")
if problems:
    print(json.dumps(prices, indent=1))
    sys.exit("::error::Gas prices not updated: " + "; ".join(problems))

with open(sys.argv[1], "w") as output:
    json.dump({"week": week, "prices": prices}, output, indent=1, sort_keys=True)
print(open(sys.argv[1]).read())
