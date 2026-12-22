import XCTest
@testable import ForecastMyRoute

final class WeatherModelAndParsingTests: XCTestCase {
    func testWMOCodeMappingAndSeverity() {
        XCTAssertEqual(WeatherCondition(wmoCode: 0), .clearSky)
        XCTAssertEqual(WeatherCondition(wmoCode: 0).baseSeverity, .clear)
        XCTAssertEqual(WeatherCondition(wmoCode: 63), .lightRain)
        XCTAssertEqual(WeatherCondition(wmoCode: 63).baseSeverity, .caution)
        XCTAssertEqual(WeatherCondition(wmoCode: 95), .thunderstorm)
        XCTAssertEqual(WeatherCondition(wmoCode: 95).baseSeverity, .severe)
        XCTAssertEqual(WeatherCondition(wmoCode: 0).sfSymbol(isDay: true), "sun.max.fill")
        XCTAssertEqual(WeatherCondition(wmoCode: 0).sfSymbol(isDay: false), "moon.stars.fill")
    }

    func testDecodeSingleAndBatchOpenMeteoPayloads() throws {
        let singleJSON = """
        {
          "latitude": 37.77,
          "longitude": -122.42,
          "hourly": {
            "time": ["2026-12-22T12:00", "2026-12-22T13:00"],
            "temperature_2m": [15.5, 16.2],
            "apparent_temperature": [14.0, 15.0],
            "precipitation_probability": [10, 45],
            "precipitation": [0.0, 1.2],
            "weather_code": [1, 61],
            "wind_speed_10m": [12.0, 18.0],
            "wind_gusts_10m": [20.0, 32.0],
            "visibility": [16000.0, 8000.0],
            "is_day": [1, 1]
          }
        }
        """

        let singleDecoded = try OpenMeteoWeatherService.decodeLocationResponses(from: Data(singleJSON.utf8))
        XCTAssertEqual(singleDecoded.count, 1)
        XCTAssertEqual(singleDecoded[0].hourly.temperature2m.first ?? nil, 15.5)

        let batchJSON = "[\(singleJSON), \(singleJSON)]"
        let batchDecoded = try OpenMeteoWeatherService.decodeLocationResponses(from: Data(batchJSON.utf8))
        XCTAssertEqual(batchDecoded.count, 2)
    }

    func testDepartureComparisonRanksClearWindowHigherThanStorm() throws {
        let json = """
        {
          "latitude": 38.0,
          "longitude": -121.0,
          "hourly": {
            "time": ["2026-12-22T12:00", "2026-12-22T13:00", "2026-12-22T14:00"],
            "temperature_2m": [10.0, 14.0, 18.0],
            "apparent_temperature": [8.0, 13.0, 18.0],
            "precipitation_probability": [95, 20, 0],
            "precipitation": [8.0, 0.2, 0.0],
            "weather_code": [95, 2, 0],
            "wind_speed_10m": [42.0, 15.0, 8.0],
            "wind_gusts_10m": [68.0, 22.0, 12.0],
            "visibility": [900.0, 12000.0, 16000.0],
            "is_day": [1, 1, 1]
          }
        }
        """
        let responses = try OpenMeteoWeatherService.decodeLocationResponses(from: Data(json.utf8))
        let baseDate = OpenMeteoWeatherService.parseOpenMeteoDates(["2026-12-22T12:00"]).first!
        let waypoint = RouteWaypoint(
            index: 0,
            coordinate: Coordinate(latitude: 38.0, longitude: -121.0),
            distanceFromStartMeters: 0,
            expectedTravelTimeSeconds: 0,
            eta: baseDate,
            localityName: "Origin",
            isOrigin: true
        )

        let comparisons = OpenMeteoWeatherService.buildDepartureComparisons(
            waypoints: [waypoint],
            responses: responses,
            baseDeparture: baseDate,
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
