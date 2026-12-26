import XCTest
@testable import ForecastMyRoute

final class WidgetTests: XCTestCase {
    private let suite = "WidgetTests"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    func testPlaceIsSharedAndOnlyRealChangesRefreshWidgets() {
        XCTAssertNil(WidgetPlace.load(from: defaults))
        XCTAssertTrue(place(latitude: 30.19).save(to: defaults))
        XCTAssertEqual(WidgetPlace.load(from: defaults), place(latitude: 30.19))
        XCTAssertFalse(place(latitude: 30.19).save(to: defaults))
        // A few steps away is still the same place.
        XCTAssertFalse(place(latitude: 30.1901).save(to: defaults))
        XCTAssertTrue(place(latitude: 31).save(to: defaults))
        XCTAssertTrue(place(latitude: 31, fahrenheit: false).save(to: defaults))
    }

    func testForecastPicksTheRightHourAndNeverAnotherPlace() {
        let start = Date(timeIntervalSince1970: 1_798_000_000)
        let forecast = WidgetForecast(
            locationKey: place(latitude: 30.19).locationKey,
            fetchedAt: start,
            hours: (0..<4).map {
                WidgetForecast.Hour(
                    date: start.addingTimeInterval(Double($0) * 3600), celsius: Double($0),
                    symbol: "sun.max", condition: "Clear", rainChance: 0
                )
            },
            days: []
        )
        XCTAssertEqual(forecast.hour(at: start.addingTimeInterval(5400))?.celsius, 1)
        XCTAssertEqual(forecast.hours(after: start.addingTimeInterval(5400), count: 5).map(\.celsius), [2, 3])
        // Once the forecast runs out, showing nothing beats showing old weather.
        XCTAssertNil(forecast.hour(at: start.addingTimeInterval(5 * 3600)))

        forecast.save(to: defaults)
        XCTAssertEqual(WidgetForecast.load(for: place(latitude: 30.19), from: defaults), forecast)
        XCTAssertNil(WidgetForecast.load(for: place(latitude: 31), from: defaults))
    }

    func testMostSevereAlertShowsUntilItEnds() throws {
        let json = """
        {"features": [
          {"properties": {"event": "Frost Advisory", "severity": "Minor", "expires": "2026-12-26T09:00:00-05:00", "ends": null}},
          {"properties": {"event": "Freeze Warning", "severity": "Moderate",
                          "expires": "2026-12-26T02:00:00-05:00", "ends": "2026-12-26T08:00:00-05:00"}}
        ]}
        """
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-26T05:00:00Z"))
        var forecast = WidgetForecast(locationKey: "", fetchedAt: now, hours: [], days: [])
        XCTAssertNil(forecast.alert(at: now))

        forecast.alerts = try WidgetAlertSource.parse(Data(json.utf8))
        XCTAssertEqual(forecast.alert(at: now)?.name, "Freeze Warning")
        // Its message expires at 2 AM, but the freeze itself lasts until 8.
        XCTAssertEqual(forecast.alert(at: now.addingTimeInterval(7.5 * 3600))?.name, "Freeze Warning")
        XCTAssertEqual(forecast.alert(at: now.addingTimeInterval(8.5 * 3600))?.name, "Frost Advisory")
        XCTAssertNil(forecast.alert(at: now.addingTimeInterval(9.5 * 3600)))
    }

    func testFiveDaysStartWithTodayEvenAfterMidnight() {
        let start = Date(timeIntervalSince1970: 1_798_000_000)
        let forecast = WidgetForecast(
            locationKey: "", fetchedAt: start, hours: [],
            days: (0..<7).map {
                WidgetForecast.Day(
                    date: start.addingTimeInterval(Double($0) * 86_400), lowCelsius: Double($0), highCelsius: 20,
                    symbol: "sun.max", rainChance: 0
                )
            }
        )
        XCTAssertEqual(forecast.days(from: start.addingTimeInterval(60), count: 5).map(\.lowCelsius), [0, 1, 2, 3, 4])
        XCTAssertEqual(forecast.days(from: start.addingTimeInterval(86_460), count: 5).map(\.lowCelsius), [1, 2, 3, 4, 5])
    }

    func testMessagesSuitTheWeatherAndChange() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let noon = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-26T12:00:00Z"))
        func hour(_ symbol: String, _ celsius: Double) -> WidgetForecast.Hour {
            WidgetForecast.Hour(date: noon, celsius: celsius, symbol: symbol, condition: "", rainChance: 0)
        }
        func mood(_ symbol: String, _ celsius: Double, after hours: Double = 0) -> CheerfulMessage.Mood {
            CheerfulMessage.mood(for: hour(symbol, celsius), at: noon.addingTimeInterval(hours * 3600), in: utc)
        }

        XCTAssertEqual(mood("cloud.bolt.rain", 25), .storm)
        XCTAssertEqual(mood("cloud.rain", 15), .rain)
        XCTAssertEqual(mood("cloud.snow", -2), .snow)
        XCTAssertEqual(mood("thermometer.snowflake", -15), .freezing)
        XCTAssertEqual(mood("moon.stars", 0, after: 12), .freezing)
        XCTAssertEqual(mood("moon.stars", 15, after: 12), .night)
        XCTAssertEqual(mood("sun.max", 35), .hot)
        XCTAssertEqual(mood("sun.max", 20, after: -4), .morning)
        XCTAssertEqual(mood("sun.max", 20), .sunny)
        XCTAssertEqual(mood("cloud", 20), .cloudy)

        let sunny = hour("sun.max", 20)
        let first = CheerfulMessage.text(for: sunny, at: noon, in: utc)
        XCTAssertEqual(CheerfulMessage.text(for: sunny, at: noon.addingTimeInterval(2 * 3600), in: utc), first)
        XCTAssertNotEqual(CheerfulMessage.text(for: sunny, at: noon.addingTimeInterval(3 * 3600), in: utc), first)

        for mood in CheerfulMessage.Mood.allCases {
            let messages = CheerfulMessage.messages(for: mood)
            XCTAssertEqual(Set(messages).count, messages.count)
            // Longer ones wouldn't fit the small widget.
            XCTAssertTrue(messages.allSatisfy { $0.count <= 36 })
        }
    }

    private func place(latitude: Double, fahrenheit: Bool = true) -> WidgetPlace {
        WidgetPlace(name: "Home", latitude: latitude, longitude: -82.64, timeZoneIdentifier: "America/New_York", usesFahrenheit: fahrenheit)
    }
}
