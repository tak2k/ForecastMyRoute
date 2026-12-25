"""Checks that the App Store Connect key works and the app listing exists. Reads only; changes nothing."""
import base64
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1/"


def fail(message):
    print(f"::error::{message}")
    sys.exit(1)


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def raw_signature(der):
    """Converts openssl's DER signature to the 64-byte form that JWTs use."""
    parts, position = [], 2
    for _ in range(2):
        length = der[position + 1]
        value = der[position + 2 : position + 2 + length]
        parts.append(value.lstrip(b"\0").rjust(32, b"\0"))
        position += 2 + length
    return b"".join(parts)


def make_token(key_id, issuer_id, private_key):
    now = int(time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    claims = {"iss": issuer_id, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    unsigned = ".".join(b64(json.dumps(part).encode()) for part in (header, claims))
    with tempfile.NamedTemporaryFile("w", suffix=".p8") as key_file:
        key_file.write(private_key.strip() + "\n")
        key_file.flush()
        result = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", key_file.name],
            input=unsigned.encode(),
            capture_output=True,
        )
    if result.returncode != 0:
        fail("APP_STORE_CONNECT_PRIVATE_KEY isn't a valid key. Paste the whole .p8 file, including the BEGIN and END lines.")
    return f"{unsigned}.{b64(raw_signature(result.stdout))}"


def get(token, path, **query):
    request = urllib.request.Request(
        API + path + "?" + urllib.parse.urlencode(query),
        headers={"Authorization": f"Bearer {token}"},
    )
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 401:
            fail("Apple rejected the key. Check that the Key ID, Issuer ID and .p8 file all belong to the same team key and that it hasn't been revoked.")
        if error.code == 403:
            fail("The key works but isn't allowed to do this. Check that its access is Admin and that there are no new Apple agreements to accept.")
        fail(f"App Store Connect answered with HTTP {error.code}.")


bundle_id = os.environ["BUNDLE_ID"]
token = make_token(
    os.environ["APP_STORE_CONNECT_API_KEY_ID"].strip(),
    os.environ["APP_STORE_CONNECT_ISSUER_ID"].strip(),
    os.environ["APP_STORE_CONNECT_PRIVATE_KEY"],
)

apps = get(token, "apps", limit=200)["data"]
print("The key works.")

ids = get(token, "bundleIds", limit=200, include="bundleIdCapabilities")
registered = [item for item in ids["data"] if item["attributes"]["identifier"] == bundle_id]
if not registered:
    for item in ids["data"]:
        found = item["attributes"]["identifier"]
        if found.lower() == bundle_id.lower():
            listed = any(app["attributes"]["bundleId"] == found for app in apps)
            print(f"App listing using {found}: {'yes' if listed else 'no'}")
            fail(f"The app ID is registered as {found}, but the project uses {bundle_id}. Capital letters have to match.")
    fail(f"The app ID {bundle_id} isn't registered. Add it under Certificates, Identifiers & Profiles.")
print(f"The app ID {bundle_id} is registered.")

if not any(app["attributes"]["bundleId"] == bundle_id for app in apps):
    fail(f"There's no app listing for {bundle_id}. In App Store Connect, open Apps, press + and create a New App with this ID.")
print("The app listing exists.")

wanted = {item["id"] for item in registered[0].get("relationships", {}).get("bundleIdCapabilities", {}).get("data", [])}
capabilities = sorted(
    item["attributes"]["capabilityType"]
    for item in ids.get("included", [])
    if item["type"] == "bundleIdCapabilities" and item["id"] in wanted
)
print("Capabilities turned on:", ", ".join(capabilities) or "none")

# The widgets are a separate program to Apple, with an ID and capabilities of their own.
widget_id = bundle_id + ".widget"
widget = next((item for item in ids["data"] if item["attributes"]["identifier"] == widget_id), None)
if widget is None:
    similar = [i["attributes"]["identifier"] for i in ids["data"] if i["attributes"]["identifier"].lower() == widget_id.lower()]
    fail(f"The widget ID {widget_id} isn't registered." + (f" Found {similar[0]}, but capital letters have to match." if similar else ""))
widget_wanted = {item["id"] for item in widget.get("relationships", {}).get("bundleIdCapabilities", {}).get("data", [])}
widget_capabilities = sorted(
    item["attributes"]["capabilityType"]
    for item in ids.get("included", [])
    if item["type"] == "bundleIdCapabilities" and item["id"] in widget_wanted
)
print("Widget capabilities turned on:", ", ".join(widget_capabilities) or "none")
for name, turned_on in ((bundle_id, capabilities), (widget_id, widget_capabilities)):
    missing = {"APP_GROUPS", "WEATHERKIT"} - set(turned_on)
    if missing:
        fail(f"{name} is missing: {', '.join(sorted(missing))}.")

# The IDs in PlusStore.swift have to exist, or the app has nothing to sell.
WANTED_PLANS = {"skylineforecast.plus.monthly": "ONE_MONTH", "skylineforecast.plus.yearly": "ONE_YEAR"}
app_id = next(app["id"] for app in apps if app["attributes"]["bundleId"] == bundle_id)
found_plans = {}
for group in get(token, f"apps/{app_id}/subscriptionGroups", limit=50)["data"]:
    for plan in get(token, f"subscriptionGroups/{group['id']}/subscriptions", limit=50)["data"]:
        details = plan["attributes"]
        found_plans[details["productId"]] = details.get("subscriptionPeriod")
        prices = get(
            token,
            f"subscriptions/{plan['id']}/prices",
            **{"filter[territory]": "USA", "include": "subscriptionPricePoint"},
        )
        usd = [
            item["attributes"]["customerPrice"]
            for item in prices.get("included", [])
            if item["type"] == "subscriptionPricePoints"
        ]
        offers = get(token, f"subscriptions/{plan['id']}/introductoryOffers", **{"filter[territory]": "USA"})["data"]
        trials = [f"{o['attributes']['offerMode']} {o['attributes']['duration']}" for o in offers]
        print(
            f"Plan {details['productId']}: {details.get('subscriptionPeriod')}, state {details.get('state')},"
            f" US price {', '.join(usd) or 'not set'}, intro offer {', '.join(trials) or 'none'}"
        )
for product_id, period in WANTED_PLANS.items():
    if product_id not in found_plans:
        fail(f"There's no subscription with the product ID {product_id}. Found: {', '.join(found_plans) or 'none'}.")
    if found_plans[product_id] != period:
        fail(f"{product_id} lasts {found_plans[product_id]}, but should last {period}.")
