import WeatherKit
import XCTest
@testable import ForecastMyRoute

private typealias WeatherCondition = ForecastMyRoute.WeatherCondition

final class WeatherModelAndParsingTests: XCTestCase {
    func testConditionSeverityAndIcons() {
        XCTAssertEqual(WeatherCondition.clearSky.baseSeverity, .clear)
        XCTAssertEqual(WeatherCondition.lightRain.baseSeverity, .caution)
        XCTAssertEqual(WeatherCondition.thunderstorm.baseSeverity, .severe)
        XCTAssertEqual(WeatherCondition.clearSky.sfSymbol(isDay: true), "sun.max.fill")
        XCTAssertEqual(WeatherCondition.clearSky.sfSymbol(isDay: false), "moon.stars.fill")
    }

    func testAppleWeatherConditionMapping() {
        XCTAssertEqual(WeatherCondition(WeatherKit.WeatherCondition.clear, cloudCover: 0), .clearSky)
        XCTAssertEqual(WeatherCondition(WeatherKit.WeatherCondition.rain, cloudCover: 1), .lightRain)
        XCTAssertEqual(WeatherCondition(WeatherKit.WeatherCondition.windy, cloudCover: 0.9), .overcast)
        XCTAssertEqual(WeatherCondition(WeatherKit.WeatherCondition.windy, cloudCover: 0.1), .clearSky)

        for dangerous in [WeatherKit.WeatherCondition.blizzard, .hurricane, .freezingRain, .sleet, .strongStorms] {
            XCTAssertEqual(WeatherCondition(dangerous, cloudCover: 1).baseSeverity, .severe)
        }
    }

    func testWeatherErrorsKeepAppleErrorCode() {
        let setupError = NSError(domain: "WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors", code: 2)
        let setupMessage = WeatherServiceError(weatherKitError: setupError).localizedDescription
        XCTAssertTrue(setupMessage.contains("WDSJWTAuthenticatorServiceListener.Errors 2"))

        let offlineMessage = WeatherServiceError(weatherKitError: URLError(.notConnectedToInternet)).localizedDescription
        XCTAssertTrue(offlineMessage.contains("Check your connection"))
    }

    func testDepartureComparisonRanksClearWindowHigherThanStorm() {
        let start = ISO8601DateFormatter().date(from: "2026-12-22T12:00:00Z")!
        let storm = HourlyConditions(
            date: start,
            temperatureCelsius: 10,
            apparentTemperatureCelsius: 8,
            precipitationProbability: 95,
            precipitationMM: 8,
            windSpeedKmh: 42,
            windGustsKmh: 68,
            visibilityMeters: 900,
            condition: .thunderstorm,
            isDay: true
        )
        let clear = HourlyConditions(
            date: start.addingTimeInterval(2 * 3600),
            temperatureCelsius: 18,
            apparentTemperatureCelsius: 18,
            precipitationProbability: 0,
            precipitationMM: 0,
            windSpeedKmh: 8,
            windGustsKmh: 12,
            visibilityMeters: 16000,
            condition: .clearSky,
            isDay: true
        )
        let waypoint = RouteWaypoint(
            index: 0,
            coordinate: Coordinate(latitude: 38.0, longitude: -121.0),
            distanceFromStartMeters: 0,
            expectedTravelTimeSeconds: 0,
            eta: start,
            localityName: "Origin",
            isOrigin: true
        )

        let comparisons = RouteForecastBuilder.buildDepartureComparisons(
            waypoints: [waypoint],
            hourly: [[storm, clear]],
            baseDeparture: start,
            totalDuration: 3600,
            offsetsHours: [0, 2]
        )

        XCTAssertEqual(comparisons.count, 2)
        XCTAssertLessThan(comparisons[0].safetyScore, comparisons[1].safetyScore)
        XCTAssertEqual(comparisons[0].worstSeverity, .severe)
        XCTAssertEqual(comparisons[1].worstSeverity, .clear)
    }

    func testNWSAlertParsingAndWindowOverlap() throws {
        let nwsJSON = """
        {
          "features": [
            {
              "id": "urn:oid:2.49.0.1.840.0.12345",
              "properties": {
                "event": "Winter Storm Warning",
                "severity": "Severe",
                "headline": "Winter Storm Warning issued for Sierra Nevada",
                "description": "Heavy snow expected above 5000 feet.",
                "instruction": "Delay travel if possible.",
                "areaDesc": "Greater Lake Tahoe Area",
                "effective": "2026-12-22T10:00:00Z",
                "expires": "2026-12-22T22:00:00Z"
              }
            }
          ]
        }
        """

        let alerts = try NWSAlertService.parseAlerts(from: Data(nwsJSON.utf8))
        XCTAssertEqual(alerts.count, 1)
        XCTAssertEqual(alerts[0].event, "Winter Storm Warning")
        XCTAssertEqual(alerts[0].severity, .severe)

        let formatter = ISO8601DateFormatter()
        let duringStart = formatter.date(from: "2026-12-22T12:00:00Z")!
        let duringEnd = formatter.date(from: "2026-12-22T16:00:00Z")!
        XCTAssertTrue(alerts[0].overlaps(start: duringStart, end: duringEnd))

        let afterStart = formatter.date(from: "2026-12-23T02:00:00Z")!
        let afterEnd = formatter.date(from: "2026-12-23T05:00:00Z")!
        XCTAssertFalse(alerts[0].overlaps(start: afterStart, end: afterEnd))
    }
}
