import SwiftUI
import XCTest
@testable import ForecastMyRoute

@MainActor
final class HomeWeatherTests: XCTestCase {
    private let denver = Coordinate(latitude: 39.74, longitude: -104.99)
    private let miami = Coordinate(latitude: 25.76, longitude: -80.19)

    func testRecentForecastIsReusedUntilForced() async {
        let service = StubWeather()
        let viewModel = HomeWeatherViewModel(service: service)

        await viewModel.load(denver)
        await viewModel.load(Coordinate(latitude: 39.741, longitude: -104.991))
        var calls = await service.calls
        XCTAssertEqual(calls, 1)

        await viewModel.load(denver, force: true)
        calls = await service.calls
        XCTAssertEqual(calls, 2)
    }

    func testFailureNeverShowsAnotherPlacesWeather() async {
        let service = StubWeather()
        let viewModel = HomeWeatherViewModel(service: service)
        await viewModel.load(denver)
        XCTAssertNotNil(viewModel.weather)

        await service.setFails(true)
        await viewModel.load(miami)
        XCTAssertNil(viewModel.weather)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoading)
    }

    func testSlowAnswerForPreviousPlaceIsIgnored() async {
        let service = StubWeather()
        await service.setSlowLatitude(denver.latitude)
        let viewModel = HomeWeatherViewModel(service: service)

        let slow = Task { await viewModel.load(denver) }
        try? await Task.sleep(for: .milliseconds(50))
        await viewModel.load(miami)
        await slow.value

        XCTAssertEqual(viewModel.weather?.current.temperatureCelsius, miami.latitude)
        XCTAssertFalse(viewModel.isLoading)
    }

    func testSavedPlacesPersistAndRemovingTheShownOneFallsBack() throws {
        let name = "HomeWeatherTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        let place = RouteLocation(name: "Denver", subtitle: "Colorado", coordinate: denver)

        let store = PlacesStore(defaults: defaults)
        store.select(place)
        store.select(place)
        XCTAssertEqual(store.places, [place])

        let reopened = PlacesStore(defaults: defaults)
        XCTAssertEqual(reopened.selected, place)
        reopened.remove(place)
        XCTAssertNil(reopened.selected)
        XCTAssertTrue(PlacesStore(defaults: defaults).places.isEmpty)
    }

    func testTemperatureSpan() {
        let days = [makeDay(0, low: 0, high: 10), makeDay(1, low: 5, high: 20)]
        XCTAssertEqual(days[0].temperatureSpan(within: days), 0...0.5)
        XCTAssertEqual(days[1].temperatureSpan(within: days), 0.25...1)
        let flat = [makeDay(0, low: 5, high: 5)]
        XCTAssertEqual(flat[0].temperatureSpan(within: flat), 0...1)
    }

    func testTimesUseThePlacesTimeZone() throws {
        let noonUTC = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-22T12:00:00Z"))
        let settings = AppSettings()
        let denverZone = try XCTUnwrap(TimeZone(identifier: "America/Denver"))
        let tokyoZone = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        XCTAssertTrue(settings.formatHour(noonUTC, in: denverZone).contains("5"))
        XCTAssertTrue(settings.formatHour(noonUTC, in: tokyoZone).contains("9") || settings.formatHour(noonUTC, in: tokyoZone).contains("21"))
    }

    /// Draws the screen with made-up data and saves it, so the build can be checked by eye.
    func testDrawWeatherScreen() throws {
        let folder = URL(fileURLWithPath: "/tmp/skyline-screens")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let settings = AppSettings()
        settings.temperatureUnit = .fahrenheit
        settings.distanceUnit = .miles

        for (name, style) in [("light", UIUserInterfaceStyle.light), ("dark", .dark)] {
            let view = HomeWeatherContent(
                weather: makeWeather(temperature: 6, isDay: style == .light),
                placeName: "Denver, CO",
                coordinate: denver,
                driveDestination: RouteLocation(name: "Denver, CO", subtitle: "", coordinate: denver),
                onPlanDrive: { _ in }
            )
            .padding(16)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(BSColor.tertiaryBackground)
            .environment(settings)

            let controller = UIHostingController(rootView: view)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 2000))
            window.overrideUserInterfaceStyle = style
            window.rootViewController = controller
            window.isHidden = false
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(1))

            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            try XCTUnwrap(image.pngData()).write(to: folder.appendingPathComponent("weather-\(name).png"))
            window.isHidden = true
        }
    }
}

private func makeDay(_ offset: Int, low: Double, high: Double) -> DailyConditions {
    let date = Date().addingTimeInterval(Double(offset) * 86_400)
    let conditions: [WeatherCondition] = [.partlyCloudy, .lightSnow, .clearSky, .lightRain]
    let rainChances: [Int] = [0, 70, 5, 40]
    return DailyConditions(
        date: date,
        condition: conditions[offset % 4],
        lowCelsius: low,
        highCelsius: high,
        precipitationProbability: rainChances[offset % 4],
        sunrise: date,
        sunset: date.addingTimeInterval(9 * 3600)
    )
}

private func makeHour(_ hour: Int, temperature: Double) -> HourlyConditions {
    let offset = Double(hour)
    let condition: WeatherCondition = hour < 4 ? .clearSky : .lightSnow
    return HourlyConditions(
        date: Date().addingTimeInterval(offset * 3600),
        temperatureCelsius: temperature - offset / 3,
        apparentTemperatureCelsius: temperature,
        precipitationProbability: hour * 4,
        precipitationMM: 0,
        windSpeedKmh: 10,
        windGustsKmh: 12,
        visibilityMeters: 16_000,
        condition: condition,
        isDay: hour < 6
    )
}

private func makeWeather(temperature: Double, isDay: Bool = true) -> LocalWeather {
    let current = CurrentConditions(
        temperatureCelsius: temperature,
        apparentTemperatureCelsius: temperature - 3,
        dewPointCelsius: -4,
        humidity: 0.42,
        pressureHPa: 1016,
        uvIndex: 3,
        windSpeedKmh: 18,
        windGustsKmh: 34,
        visibilityMeters: 16_000,
        condition: .partlyCloudy,
        isDay: isDay
    )
    let hourly: [HourlyConditions] = (0..<24).map { makeHour($0, temperature: temperature) }
    let daily: [DailyConditions] = (0..<10).map { (day: Int) -> DailyConditions in
        let low = Double(day % 4) * -5.0
        let high = 6.0 + Double(day % 3) * 4.0
        return makeDay(day, low: low, high: high)
    }
    let alert = WeatherAlert(
        id: "1",
        event: "Winter Weather Advisory",
        severity: .moderate,
        headline: "Winter Weather Advisory until 6 AM",
        descriptionText: "",
        instruction: nil,
        areaDescription: "Denver",
        effective: nil,
        expires: nil
    )
    return LocalWeather(
        current: current,
        hourly: hourly,
        daily: daily,
        alerts: [alert],
        alertCheckFailed: false,
        timeZone: .current,
        fetchedAt: Date(),
        nextHour: (0..<60).map { (minute: Int) -> MinutePrecipitation in
            MinutePrecipitation(
                date: Date().addingTimeInterval(Double(minute) * 60),
                chance: 0.8,
                intensityMMPerHour: minute < 12 ? 0 : Double(minute) / 10,
                kind: .snow
            )
        }
    )
}

/// Reports the latitude as the temperature, so tests can tell places apart.
private actor StubWeather: LocalWeatherProviding {
    private(set) var calls = 0
    private var fails = false
    private var slowLatitude: Double?

    func setFails(_ value: Bool) { fails = value }
    func setSlowLatitude(_ value: Double) { slowLatitude = value }

    func fetchHours(at coordinate: Coordinate, from start: Date, to end: Date) async throws -> [HourlyConditions] {
        []
    }

    func fetchLocalWeather(at coordinate: Coordinate) async throws -> LocalWeather {
        calls += 1
        if fails { throw WeatherServiceError.offline }
        if coordinate.latitude == slowLatitude {
            try? await Task.sleep(for: .milliseconds(300))
        }
        return makeWeather(temperature: coordinate.latitude)
    }
}
