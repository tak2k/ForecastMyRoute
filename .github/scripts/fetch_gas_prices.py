"""Turns EIA's weekly pump price spreadsheets into the small JSON file the app downloads."""
import datetime
import json
import sys
import urllib.request

import xlrd

FILES = [
    "https://www.eia.gov/petroleum/gasdiesel/xls/pswrgvwall.xls",
    "https://www.eia.gov/petroleum/gasdiesel/xls/psw18vwall.xls",
]
# The middle part of EIA's series names, such as EMM_EPMR_PTE_SFL_DPG.
GRADES = {"EPMR": "regular", "EPMM": "midgrade", "EPMP": "premium", "EPD2D": "diesel"}
REGIONS = ["R1X", "R1Y", "R1Z", "R20", "R30", "R40", "R50"]
STATES = ["SCA", "SCO", "SFL", "SMA", "SMN", "SNY", "SOH", "STX", "SWA"]


def read(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (weekly gas price update)"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return xlrd.open_workbook(file_contents=response.read())


prices = {}
weeks = set()
for url in FILES:
    book = read(url)
    for sheet in book.sheets():
        key_row = next((r for r in range(min(5, sheet.nrows)) if sheet.cell_value(r, 0) == "Sourcekey"), None)
        if key_row is None:
            continue
        last = sheet.nrows - 1
        while last > key_row and sheet.cell_type(last, 0) != xlrd.XL_CELL_DATE:
            last -= 1
        week = xlrd.xldate_as_datetime(sheet.cell_value(last, 0), book.datemode).date()
        for column in range(1, sheet.ncols):
            parts = str(sheet.cell_value(key_row, column)).split("_")
            if len(parts) != 5 or parts[1] not in GRADES or parts[3] not in REGIONS + STATES:
                continue
            value = sheet.cell_value(last, column)
            if isinstance(value, float):
                prices.setdefault(parts[3], {})[GRADES[parts[1]]] = round(value, 3)
                weeks.add(week)

problems = []
for area in REGIONS + STATES:
    # EIA publishes state diesel prices for California only; the app uses the region for the rest.
    wanted = set(GRADES.values()) if area in REGIONS + ["SCA"] else {"regular", "midgrade", "premium"}
    missing = wanted - set(prices.get(area, {}))
    if missing:
        problems.append(f"{area} is missing {', '.join(sorted(missing))}")
if any(not 1 < price < 15 for area in prices.values() for price in area.values()):
    problems.append("a price is outside $1 to $15")
if len(weeks) != 1:
    problems.append(f"the files cover different weeks: {sorted(map(str, weeks))}")
elif (datetime.date.today() - min(weeks)).days > 21:
    problems.append(f"the newest prices are from {min(weeks)}")
if problems:
    print(json.dumps(prices, indent=1))
    sys.exit("::error::Gas prices not updated: " + "; ".join(problems))

with open(sys.argv[1], "w") as output:
    json.dump({"week": str(weeks.pop()), "prices": prices}, output, indent=1, sort_keys=True)
print(open(sys.argv[1]).read())
