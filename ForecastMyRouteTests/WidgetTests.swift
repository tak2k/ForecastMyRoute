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

    private func place(latitude: Double, fahrenheit: Bool = true) -> WidgetPlace {
        WidgetPlace(name: "Home", latitude: latitude, longitude: -82.64, timeZoneIdentifier: "America/New_York", usesFahrenheit: fahrenheit)
    }
}
