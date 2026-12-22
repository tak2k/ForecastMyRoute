# ForecastMyRoute

**ForecastMyRoute** is a native SwiftUI iOS & iPadOS road-trip weather app that maps your drive with **ETA-matched weather along your route**, active **National Weather Service severe alerts**, a **Best Time to Leave** departure optimizer, and **Gas Stations, Restaurants, and Hotels** discovered along your corridor.

Built with **100% free, zero-API-key data sources** out of the box:
- **Apple MapKit** (`MKDirections`, `MKLocalSearch`, `MKLocalSearchCompleter`) for driving routes, autocomplete, and gas/restaurant/hotel discovery
- **Open-Meteo** batch hourly forecasting matched to your exact arrival time at each checkpoint
- **National Weather Service (NWS)** active weather alerts for US routes

---

## Features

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
Every push to `main` runs `.github/workflows/ios-ci.yml` on GitHub’s `macos-15` runner:
- Generates `ForecastMyRoute.xcodeproj`
- Compiles the iOS app
- Runs all XCTest unit tests in `ForecastMyRouteTests`

### 2. Recommended Path to TestFlight & App Store: **Apple Xcode Cloud**
Your Apple Developer Program membership (\$99/yr) includes **25 free hours/month of Apple Xcode Cloud**, which can be configured from Safari on your iPad:

1. In [App Store Connect](https://appstoreconnect.apple.com):
   - Register a unique Bundle ID (e.g. `com.yourname.forecastmyroute`) under **Certificates, Identifiers & Profiles** and update `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml`.
   - Create a new iOS App named **ForecastMyRoute** under **My Apps**.
2. Open **Xcode Cloud** in App Store Connect and connect this GitHub repository.
3. Apple automatically detects `ci_scripts/ci_post_clone.sh`, installs XcodeGen, builds `ForecastMyRoute`, signs it automatically, and pushes it straight to **TestFlight** on your iPad and iPhone!
4. Once tested on TestFlight, submit your build directly to the **iOS App Store** from App Store Connect.

### 3. Alternative Path: **GitHub Actions → TestFlight**
If you prefer releasing from GitHub’s Actions tab:
1. Create an **App Store Connect API Key** (Role: *App Manager*) in App Store Connect → Users & Access → Integrations → App Store Connect API.
2. Add these **Repository Secrets** in GitHub (`Settings → Secrets and variables → Actions`):
   - `APPLE_TEAM_ID` — Your 10-character Apple Developer Team ID
   - `APP_STORE_CONNECT_API_KEY_ID` — Your API Key ID
   - `APP_STORE_CONNECT_ISSUER_ID` — Your Issuer UUID
   - `APP_STORE_CONNECT_PRIVATE_KEY` — Full contents of the downloaded `.p8` key file
3. Optionally set repository variable `APP_BUNDLE_ID` to your registered Bundle ID.
4. Go to **Actions → Release to TestFlight → Run workflow** (or push a tag like `v1.0.0`).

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
│   ├── Services/                       # RouteSamplingEngine, OpenMeteo, NWS, MapKit & Location
│   ├── ViewModels/                     # RoutePlannerViewModel
│   ├── Views/                          # Map, Planner, Timeline, Stops, Optimizer, Trips & Settings
│   └── Resources/                      # Assets.xcassets (AppIcon, colors) & Entitlements
└── ForecastMyRouteTests/               # Unit tests for route geometry, weather & alert parsing
```
