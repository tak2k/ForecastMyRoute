import CoreLocation
import Foundation
import WeatherKit

enum WeatherServiceError: LocalizedError {
    case emptyWaypoints
    case forecastUnavailable
    case offline
    case serviceUnavailable(code: String)

    var errorDescription: String? {
        switch self {
        case .emptyWaypoints:
            return "No route points were available for weather forecasting."
        case .forecastUnavailable:
            return "No forecast is available for part of this drive. Try an earlier departure time."
        case .offline:
            return "Apple Weather couldn't be reached. Check your connection and try again."
        case .serviceUnavailable(let code):
            return "Apple Weather didn't return a forecast. Try again in a few minutes. (Error: \(code))"
        }
    }

    /// Keeps Apple's error code, because setup problems and outages otherwise look like a lost connection.
    init(weatherKitError error: Error) {
        let error = error as NSError
        if error.domain == NSURLErrorDomain {
            self = .offline
        } else {
            self = .serviceUnavailable(code: "\(error.domain) \(error.code)")
        }
    }
}

struct WeatherKitService: WeatherProviding {
    private static let comparisonOffsetsHours = [0, 1, 2, 3, 6, 12, 24]

    private let alertService: NWSAlertService

    init(alertService: NWSAlertService = NWSAlertService()) {
        self.alertService = alertService
    }

    func fetchRouteWeather(
        waypoints: [RouteWaypoint],
        departureDate: Date,
        totalDuration: TimeInterval
    ) async throws -> RouteWeatherResult {
        guard !waypoints.isEmpty else {
            throw WeatherServiceError.emptyWaypoints
        }

        async let hourlyTask = fetchHourlyConditions(for: waypoints)
        async let alertsTask = alertService.fetchAlerts(for: waypoints)

        let hourly = try await hourlyTask
        let alertLookup = await alertsTask

        guard let forecasts = RouteForecastBuilder.buildForecasts(
            waypoints: waypoints,
            hourly: hourly,
            departureOffsetSeconds: 0,
            alertsByWaypointID: alertLookup.alertsByWaypointID
        ) else {
            throw WeatherServiceError.forecastUnavailable
        }

        return RouteWeatherResult(
            forecasts: forecasts,
            alerts: RouteForecastBuilder.uniqueAlerts(in: forecasts),
            alertCheckFailed: alertLookup.checkFailed,
            departureComparisons: RouteForecastBuilder.buildDepartureComparisons(
                waypoints: waypoints,
                hourly: hourly,
                baseDeparture: departureDate,
                totalDuration: totalDuration,
                offsetsHours: Self.comparisonOffsetsHours,
                alertsByWaypointID: alertLookup.alertsByWaypointID
            )
        )
    }

    /// Fetches each checkpoint once, covering its arrival time for every compared departure.
    private func fetchHourlyConditions(for waypoints: [RouteWaypoint]) async throws -> [[HourlyConditions]] {
        let latestOffset = TimeInterval(Self.comparisonOffsetsHours.max() ?? 0) * 3600
        do {
            return try await withThrowingTaskGroup(of: (Int, [HourlyConditions]).self) { group in
                for (index, waypoint) in waypoints.enumerated() {
                    group.addTask {
                        let forecast = try await WeatherService.shared.weather(
                            for: waypoint.coordinate.clLocation,
                            including: .hourly(
                                startDate: waypoint.eta.addingTimeInterval(-3600),
                                endDate: waypoint.eta.addingTimeInterval(latestOffset + 2 * 3600)
                            )
                        )
                        return (index, forecast.forecast.map { HourlyConditions($0) })
                    }
                }

                var hourly = [[HourlyConditions]](repeating: [], count: waypoints.count)
                for try await (index, hours) in group {
                    hourly[index] = hours
                }
                return hourly
            }
        } catch {
            try Task.checkCancellation()
            throw WeatherServiceError(weatherKitError: error)
        }
    }
}

extension WeatherKitService: LocalWeatherProviding {
    func fetchLocalWeather(at coordinate: Coordinate) async throws -> LocalWeather {
        async let alertsTask = alertService.fetchAlerts(at: coordinate)
        async let timeZoneTask = Self.timeZone(at: coordinate)

        do {
            let (current, minutes, hourly, daily) = try await WeatherService.shared.weather(
                for: coordinate.clLocation,
                including: .current, .minute, .hourly, .daily
            )
            let alerts = await alertsTask
            let now = Date()
            return LocalWeather(
                current: CurrentConditions(current),
                hourly: hourly.forecast
                    .filter { $0.date > now.addingTimeInterval(-3600) }
                    .prefix(24)
                    .map { HourlyConditions($0) },
                daily: daily.forecast.map { DailyConditions($0) },
                alerts: alerts ?? [],
                alertCheckFailed: alerts == nil,
                timeZone: await timeZoneTask ?? .current,
                fetchedAt: now,
                nextHour: minutes?.forecast.map { MinutePrecipitation($0) } ?? []
            )
        } catch {
            try Task.checkCancellation()
            throw WeatherServiceError(weatherKitError: error)
        }
    }

    func fetchHours(at coordinate: Coordinate, from start: Date, to end: Date) async throws -> [HourlyConditions] {
        do {
            let forecast = try await WeatherService.shared.weather(
                for: coordinate.clLocation,
                including: .hourly(startDate: start, endDate: end)
            )
            return forecast.forecast
                .filter { $0.date >= start && $0.date < end }
                .map { HourlyConditions($0) }
        } catch {
            try Task.checkCancellation()
            throw WeatherServiceError(weatherKitError: error)
        }
    }

    private static func timeZone(at coordinate: Coordinate) async -> TimeZone? {
        try? await CLGeocoder().reverseGeocodeLocation(coordinate.clLocation).first?.timeZone
    }
}

extension CurrentConditions {
    init(_ current: CurrentWeather) {
        let windSpeed = current.wind.speed.converted(to: .kilometersPerHour).value
        self.init(
            temperatureCelsius: current.temperature.converted(to: .celsius).value,
            apparentTemperatureCelsius: current.apparentTemperature.converted(to: .celsius).value,
            dewPointCelsius: current.dewPoint.converted(to: .celsius).value,
            humidity: current.humidity,
            pressureHPa: current.pressure.converted(to: .hectopascals).value,
            uvIndex: current.uvIndex.value,
            windSpeedKmh: windSpeed,
            windGustsKmh: current.wind.gust?.converted(to: .kilometersPerHour).value ?? windSpeed,
            visibilityMeters: current.visibility.converted(to: .meters).value,
            condition: WeatherCondition(current.condition, cloudCover: current.cloudCover),
            isDay: current.isDaylight
        )
    }
}

extension MinutePrecipitation {
    init(_ minute: MinuteWeather) {
        let kind: Kind
        var chance = minute.precipitationChance
        switch minute.precipitation {
        case .rain: kind = .rain
        case .snow: kind = .snow
        case .hail, .mixed, .sleet: kind = .mix
        case .none:
            kind = .rain
            chance = 0
        @unknown default: kind = .mix
        }
        self.init(
            date: minute.date,
            chance: chance,
            intensityMMPerHour: minute.precipitationIntensity.converted(to: .metersPerSecond).value * 3_600_000,
            kind: kind
        )
    }
}

extension DailyConditions {
    init(_ day: DayWeather) {
        self.init(
            date: day.date,
            // Daily forecasts have no cloud cover, so a merely windy or hot day shows as partly cloudy.
            condition: WeatherCondition(day.condition, cloudCover: 0.5),
            lowCelsius: day.lowTemperature.converted(to: .celsius).value,
            highCelsius: day.highTemperature.converted(to: .celsius).value,
            precipitationProbability: Int((day.precipitationChance * 100).rounded()),
            sunrise: day.sun.sunrise,
            sunset: day.sun.sunset,
            uvIndex: day.uvIndex.value
        )
    }
}

extension HourlyConditions {
    init(_ hour: HourWeather) {
        let windSpeed = hour.wind.speed.converted(to: .kilometersPerHour).value
        self.init(
            date: hour.date,
            temperatureCelsius: hour.temperature.converted(to: .celsius).value,
            apparentTemperatureCelsius: hour.apparentTemperature.converted(to: .celsius).value,
            precipitationProbability: Int((hour.precipitationChance * 100).rounded()),
            precipitationMM: hour.precipitationAmount.converted(to: .millimeters).value,
            windSpeedKmh: windSpeed,
            windGustsKmh: hour.wind.gust?.converted(to: .kilometersPerHour).value ?? windSpeed,
            visibilityMeters: hour.visibility.converted(to: .meters).value,
            condition: WeatherCondition(hour.condition, cloudCover: hour.cloudCover),
            isDay: hour.isDaylight
        )
    }
}

extension WeatherCondition {
    init(_ condition: WeatherKit.WeatherCondition, cloudCover: Double) {
        switch condition {
        case .clear: self = .clearSky
        case .mostlyClear: self = .mainlyClear
        case .partlyCloudy: self = .partlyCloudy
        case .mostlyCloudy, .cloudy: self = .overcast
        case .foggy: self = .fog
        case .haze, .smoky, .blowingDust: self = .haze
        case .drizzle: self = .drizzle
        case .freezingDrizzle: self = .freezingDrizzle
        case .rain: self = .lightRain
        case .heavyRain: self = .heavyRain
        case .freezingRain: self = .freezingRain
        case .sleet, .wintryMix: self = .wintryMix
        case .snow: self = .lightSnow
        case .heavySnow, .blizzard, .blowingSnow: self = .heavySnow
        case .sunShowers: self = .rainShowers
        case .flurries, .sunFlurries: self = .snowShowers
        case .thunderstorms, .isolatedThunderstorms, .scatteredThunderstorms, .strongStorms: self = .thunderstorm
        case .hail: self = .thunderstormHail
        case .tropicalStorm, .hurricane: self = .tropicalStorm
        case .breezy, .windy, .hot, .frigid:
            // These say nothing about the sky, and wind is scored separately.
            if cloudCover > 0.6 {
                self = .overcast
            } else {
                self = cloudCover > 0.25 ? .partlyCloudy : .clearSky
            }
        @unknown default: self = .unknown
        }
    }
}
