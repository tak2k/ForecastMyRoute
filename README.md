# SkylineForecast

**SkylineForecast** is a native SwiftUI iOS & iPadOS weather app for every day. It shows current conditions, the next 24 hours, a daily forecast and severe weather alerts where you are and in your saved places. It also maps your drive with **ETA-matched weather along your route**, active **National Weather Service severe alerts**, a **Best Time to Leave** departure optimizer, and **Gas Stations, Restaurants, and Hotels** discovered along your corridor.

Data sources, none of which need an API key in the app:
- **Apple MapKit** (`MKDirections`, `MKLocalSearch`, `MKLocalSearchCompleter`) for driving routes, autocomplete, and gas/restaurant/hotel discovery
- **Apple WeatherKit** hourly forecasting matched to your arrival time at each checkpoint (500,000 calls a month are included with an Apple Developer membership; each checkpoint uses at least one)
- **National Weather Service (NWS)** active weather alerts for US routes

---

The project, its folders and the app ID still use the original name, ForecastMyRoute.

## Features

- **Widgets**: Home Screen (hourly or 5-day) and Lock Screen weather for the place last shown in the app, with active alerts and a friendly message.
- **Next Hour**: Minute-by-minute rain and snow where Apple Weather offers it.
- **Compare Forecasts**: Apple Weather beside the National Weather Service, with real differences highlighted (US only).
- **Air Quality**: The current US index from the EPA's AirNow program and local agencies.
- **Stops on Your Drive**: Add gas, food and hotels to the route. Drive time, arrival and weather count the time spent there, and Apple Maps or Google Maps gets the whole drive.
- **Radar**: The past 50 minutes of National Weather Service radar for the lower 48 states, from Iowa State University's map tiles.
- **Everyday Forecast**: Current conditions, hourly and daily forecasts, alerts and saved places, one tap away from planning a drive.
- **Weather-Colored Route Map**: Your route polyline is segmented and color-coded by driving weather severity (Clear, Fair, Caution, Hazardous), with tappable weather pins displaying SF Symbol condition icons, temperatures, precipitation %, and ETA.
- **ETA-Matched Weather Timeline**: Checkpoints spaced along your drive (reverse-geocoded to town/state names) show the forecast for the exact time you’ll pass through each area.
- **Gas Stations, Restaurants & Hotels Along the Route**: Filterable MapKit POI pins and list sorted by mile marker, showing detour distance off the highway, ETA, and weather when you arrive — plus one-tap handoff to **Apple Maps** or **Google Maps**.
- **Departure Time Optimizer ("Best Time")**: Compares leaving now vs. +1h, +2h, +3h, +6h, +12h, and +24h from the same batch forecast, scoring each window to help you dodge storms or heavy rain.
- **iPad & iPhone Adaptive UI**: Side-panel map layout on iPad and expandable bottom drawer on iPhone.
- **Saved Trips**: On-device persistence via SwiftData.

---

## Building & Publishing to the iOS App Store from an iPad (No Mac Needed)

This repository uses **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** (`project.yml`) so the Xcode project is generated cleanly on cloud macOS runners.

### 1. Automatic Build & Test CI (Already Active)
Every push to `main` runs `.github/workflows/ios-ci.yml` on GitHub’s `macos-15-intel` runner:
- Generates `ForecastMyRoute.xcodeproj`
- Compiles the iOS app
- Runs all XCTest unit tests in `ForecastMyRouteTests`

### 2. Release to TestFlight with GitHub Actions
Everything here can be done in a web browser with a paid Apple Developer membership.

1. Under **Certificates, Identifiers & Profiles**, register the app ID `Com.tak2k.forecastmyroute` and turn on **WeatherKit** under both **Capabilities** and **App Services**.
2. In [App Store Connect](https://appstoreconnect.apple.com), create a new iOS app that uses that ID.
3. Under **Users and Access → Integrations → App Store Connect API**, create a team key with the **Admin** role. Developers report that App Manager keys can't sign App Store builds this way.
4. Add these **repository secrets** in GitHub (`Settings → Secrets and variables → Actions`). Never commit them:
   - `APPLE_TEAM_ID` — your 10-character Apple Developer Team ID
   - `APP_STORE_CONNECT_API_KEY_ID` — the key ID
   - `APP_STORE_CONNECT_ISSUER_ID` — the issuer ID shown above the list of keys
   - `APP_STORE_CONNECT_PRIVATE_KEY` — the full contents of the downloaded `.p8` file
5. Go to **Actions → Release to TestFlight → Run workflow** (or push a tag like `v1.0.0`).
6. Once the build has been tested in TestFlight, submit it for review from App Store Connect.

The widgets need their own app ID, `Com.tak2k.forecastmyroute.widget`, with **WeatherKit** (under both Capabilities and App Services) and **App Groups**. Both IDs have to be in the group `group.com.tak2k.forecastmyroute`.

### Xcode Cloud (needs a Mac for setup)
`ci_scripts/ci_post_clone.sh` supports Apple's Xcode Cloud, but Apple's instructions create the first workflow in Xcode on a Mac.

---

## Project Structure

```text
├── project.yml                         # XcodeGen spec (iOS 17+ Universal iPhone & iPad)
├── ci_scripts/ci_post_clone.sh         # Apple Xcode Cloud hook
├── .github/workflows/
│   ├── ios-ci.yml                      # macOS Simulator build & unit tests
│   └── testflight.yml                  # Signed archive & TestFlight upload
├── ForecastMyRoute/
│   ├── App/                            # SwiftUI @main entry point & SwiftData container
│   ├── Models/                         # Route, weather, alert, stop, saved trip & settings models
│   ├── Services/                       # RouteSamplingEngine, WeatherKit, NWS, MapKit & Location
│   ├── ViewModels/                     # RoutePlannerViewModel
│   ├── Views/                          # Map, Planner, Timeline, Stops, Optimizer, Trips & Settings
│   └── Resources/                      # Assets.xcassets (AppIcon, colors) & Entitlements
└── ForecastMyRouteTests/               # Unit tests for route geometry, weather & alert parsing
```
