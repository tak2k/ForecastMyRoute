import XCTest
@testable import ForecastMyRoute

@MainActor
final class NewFeatureTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_000_000)

    // MARK: - Next hour

    func testRainOutlookSentences() {
        XCTAssertEqual(outlook { _ in false }?.message, "No rain or snow expected in the next hour")
        XCTAssertEqual(outlook { _ in true }?.message, "Rain for the next hour")
        XCTAssertEqual(outlook { $0 >= 12 }?.message, "Rain starting in 12 minutes")
        XCTAssertEqual(outlook { (12..<32).contains($0) }?.message, "Rain starting in 12 minutes, lasting about 20 minutes")
        XCTAssertEqual(outlook { $0 < 8 }?.message, "Rain stopping in 8 minutes")
        // One odd minute isn't rain.
        XCTAssertEqual(outlook { $0 == 20 }?.message, "No rain or snow expected in the next hour")
    }

    func testRainOutlookNeedsEnoughForecast() {
        XCTAssertNil(RainOutlook(minutes: [], now: now))
        // Fifty minutes later only ten are left.
        XCTAssertNil(RainOutlook(minutes: minutes { _ in true }, now: now.addingTimeInterval(50 * 60)))
        let later = RainOutlook(minutes: minutes { _ in false }, now: now.addingTimeInterval(20 * 60))
        XCTAssertEqual(later?.message, "No rain or snow expected in the next 39 minutes")
    }

    private func outlook(_ isWet: (Int) -> Bool) -> RainOutlook? {
        RainOutlook(minutes: minutes(isWet), now: now)
    }

    private func minutes(_ isWet: (Int) -> Bool) -> [MinutePrecipitation] {
        (0..<60).map { minute in
            MinutePrecipitation(
                date: now.addingTimeInterval(Double(minute) * 60),
                chance: 0.9,
                intensityMMPerHour: isWet(minute) ? 2 : 0,
                kind: .rain
            )
        }
    }

    // MARK: - Comparing forecasts

    func testWeatherServiceHoursAreParsed() throws {
        let json = """
        {"properties": {"periods": [
          {"startTime": "2026-12-24T21:00:00-05:00", "temperature": 68, "temperatureUnit": "F",
           "probabilityOfPrecipitation": {"unitCode": "wmoUnit:percent", "value": 86}},
          {"startTime": "2026-12-24T22:00:00-05:00", "temperature": 50, "temperatureUnit": "F",
           "probabilityOfPrecipitation": {"unitCode": "wmoUnit:percent", "value": null}}
        ]}}
        """
        let hours = try NWSForecastService.parse(Data(json.utf8))
        XCTAssertEqual(hours.map(\.temperatureCelsius), [20, 10])
        XCTAssertEqual(hours.map(\.precipitationProbability), [86, 0])
        XCTAssertEqual(hours[0].date, ISO8601DateFormatter().date(from: "2026-12-25T02:00:00Z"))
    }

    func testComparisonUsesTheSameHoursAndOnlyWholeDays() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let start = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-24T12:00:00Z"))
        let midnight = start.addingTimeInterval(-12 * 3600)
        let apple = LocalWeather(
            current: CurrentConditions(
                temperatureCelsius: 10, apparentTemperatureCelsius: 10, dewPointCelsius: 5, humidity: 0.5,
                pressureHPa: 1010, uvIndex: 1, windSpeedKmh: 5, windGustsKmh: 5, visibilityMeters: 10_000,
                condition: .clearSky, isDay: true
            ),
            hourly: (0..<24).map { hour in
                HourlyConditions(
                    date: start.addingTimeInterval(Double(hour) * 3600), temperatureCelsius: 10,
                    apparentTemperatureCelsius: 10, precipitationProbability: 20, precipitationMM: 0,
                    windSpeedKmh: 5, windGustsKmh: 5, visibilityMeters: nil, condition: .clearSky, isDay: true
                )
            },
            daily: (0..<5).map { day in
                DailyConditions(
                    date: midnight.addingTimeInterval(Double(day) * 86_400), condition: .clearSky,
                    lowCelsius: 10, highCelsius: 10, precipitationProbability: 20, sunrise: nil, sunset: nil
                )
            },
            alerts: [], alertCheckFailed: false, timeZone: utc, fetchedAt: start
        )
        // 60 hours from noon: the rest of today, then two whole days. The second one is much wetter.
        let service = (0..<60).map { hour in
            ComparableHour(
                date: start.addingTimeInterval(Double(hour) * 3600),
                temperatureCelsius: 11,
                precipitationProbability: hour >= 36 ? 80 : 25
            )
        }

        let rows = ForecastComparison(apple: apple, weatherService: service).rows
        XCTAssertEqual(rows.map(\.day), [nil, midnight.addingTimeInterval(86_400), midnight.addingTimeInterval(2 * 86_400)])
        XCTAssertEqual(rows.map(\.differs), [false, false, true])
        XCTAssertEqual(rows[2].rainGap, 60)
        XCTAssertTrue(ForecastComparison(apple: apple, weatherService: []).rows.isEmpty)
    }

    // MARK: - Air quality

    func testAirQualityUsesTheNearestCurrentReading() throws {
        let file = """
        12/24/26|12/24/26|21:00|EST|0|O|Y|Baker County|FL|30.3931|-82.3018|OZONE|26|Good|No||Florida DEP\r
        12/24/26|12/24/26|21:00|EST|0|O|N|Baker County|FL|30.3931|-82.3018|PM2.5|25|Good|No||Florida DEP\r
        12/24/26|12/25/26||EST|1|F|Y|Baker County|FL|30.3931|-82.3018|OZONE|31|Good|No||Florida DEP\r
        12/24/26|12/24/26|20:00|CST|0|O|Y|Bay County|FL|30.1442|-85.4660|PM2.5|127|Unhealthy for Sensitive Groups|No||Florida DEP\r
        """
        let readings = AirQualitySource.parse(file)
        XCTAssertEqual(readings.map(\.aqi), [26, 127])
        // 9 PM Eastern and 8 PM Central are the same moment.
        let observed = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-25T02:00:00Z"))
        XCTAssertEqual(readings.map(\.observedAt), [observed, observed])

        let lakeCity = Coordinate(latitude: 30.19, longitude: -82.64)
        let soon = observed.addingTimeInterval(1800)
        XCTAssertEqual(AirQualitySource.nearest(to: lakeCity, in: readings, now: soon)?.area, "Baker County")
        XCTAssertNil(AirQualitySource.nearest(to: Coordinate(latitude: 40, longitude: -100), in: readings, now: soon))
        XCTAssertNil(AirQualitySource.nearest(to: lakeCity, in: readings, now: observed.addingTimeInterval(6 * 3600)))
    }

    // MARK: - Stops on the drive

    func testTimeAtStopsDelaysEverythingAfterThem() {
        let plan = makePlan(stops: [stop("Diner", .restaurant, meters: 40_000), stop("Inn", .hotel, meters: 60_000)])
        XCTAssertEqual(plan.totalPauseSeconds, 645 * 60)
        XCTAssertEqual(plan.arrivalDate, now.addingTimeInterval(3600 + 645 * 60))
        // You reach a stop before waiting there.
        XCTAssertEqual(plan.arrival(atDistance: 40_000).timeIntervalSince(now), 1440, accuracy: 1)
        XCTAssertEqual(plan.arrival(atDistance: 50_000).timeIntervalSince(now), 1800 + 45 * 60, accuracy: 1)

        let waypoints = [0.0, 50_000, 100_000].enumerated().map { index, meters in
            RouteWaypoint(
                index: index,
                coordinate: plan.origin.coordinate,
                distanceFromStartMeters: meters,
                expectedTravelTimeSeconds: 0,
                eta: now,
                localityName: ""
            )
        }
        let delays = plan.stops.delaying(waypoints).map { $0.eta.timeIntervalSince(now) / 60 }
        XCTAssertEqual(delays, [0, 45, 645])
    }

    func testJoiningTheLegsOfADrive() {
        let a = Coordinate(latitude: 30, longitude: -82)
        let b = Coordinate(latitude: 31, longitude: -82)
        let c = Coordinate(latitude: 32, longitude: -82)
        let route = CalculatedRoute.joining([
            CalculatedRoute(distanceMeters: 100, expectedTravelTimeSeconds: 10, polylineCoordinates: [a, b]),
            CalculatedRoute(distanceMeters: 200, expectedTravelTimeSeconds: 20, polylineCoordinates: [b, c])
        ])
        XCTAssertEqual(route.distanceMeters, 300)
        XCTAssertEqual(route.expectedTravelTimeSeconds, 30)
        XCTAssertEqual(route.polylineCoordinates, [a, b, c])
        XCTAssertEqual(route.stopDistancesMeters, [100])
    }

    func testMapsLinksIncludeEveryStop() throws {
        let plan = makePlan(stops: [stop("Diner", .restaurant, meters: 40_000), stop("Gas", .gasStation, meters: 60_000)])
        let apple = try XCTUnwrap(NavigationHandoffService.appleMapsURL(for: plan, origin: plan.origin))
        let items = try XCTUnwrap(URLComponents(url: apple, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(items.map(\.name), ["source", "waypoint", "waypoint", "destination", "mode"])
        XCTAssertEqual(items.map(\.value), ["38.0,-122.0", "38.4,-121.5", "38.6,-121.5", "38.0,-121.0", "driving"])

        let google = try XCTUnwrap(NavigationHandoffService.googleMapsURL(for: plan, origin: nil))
        let googleItems = try XCTUnwrap(URLComponents(url: google, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertFalse(googleItems.contains { $0.name == "origin" })
        XCTAssertEqual(googleItems.first { $0.name == "waypoints" }?.value, "38.4,-121.5|38.6,-121.5")
    }

    func testSavedTripsKeepTheirStops() {
        let stops = [stop("Diner", .restaurant, meters: 40_000)]
        let plan = makePlan(stops: stops)
        let trip = SavedTrip(title: "Trip", origin: plan.origin, destination: plan.destination, stops: stops)
        XCTAssertEqual(trip.stops, stops)
        XCTAssertTrue(trip.stops.isSameTrip(as: stops))
        trip.stops = []
        XCTAssertNil(trip.stopsData)
        XCTAssertFalse(trip.stops.isSameTrip(as: stops))
    }

    func testSharedTextListsStopsAndCreditsAppleWeather() {
        let text = TripSummary.text(for: makePlan(stops: [stop("Diner", .restaurant, meters: 40_000)]), settings: AppSettings())
        XCTAssertTrue(text.contains("Driving from Start to End"))
        XCTAssertTrue(text.contains("• Diner, about"))
        XCTAssertTrue(text.contains("Apple Weather"))
    }

    private func stop(_ name: String, _ category: StopCategory, meters: Double) -> PlannedStop {
        PlannedStop(RouteStop(
            id: name,
            name: name,
            category: category,
            coordinate: Coordinate(latitude: 38 + meters / 100_000, longitude: -121.5),
            address: "",
            phoneNumber: nil,
            websiteURL: nil,
            distanceFromRouteMeters: 0,
            distanceAlongRouteMeters: meters,
            estimatedArrival: now,
            nearestForecast: nil
        ))
    }

    private func makePlan(stops: [PlannedStop]) -> RoutePlan {
        let origin = Coordinate(latitude: 38, longitude: -122)
        let destination = Coordinate(latitude: 38, longitude: -121)
        return RoutePlan(
            origin: RouteLocation(name: "Start", subtitle: "", coordinate: origin),
            destination: RouteLocation(name: "End", subtitle: "", coordinate: destination),
            departureDate: now,
            totalDistanceMeters: 100_000,
            expectedTravelTimeSeconds: 3600,
            polylineCoordinates: [origin, destination],
            segments: [],
            forecasts: [],
            alerts: [],
            departureComparisons: [],
            stops: stops
        )
    }
}
