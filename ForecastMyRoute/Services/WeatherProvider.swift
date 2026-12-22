import Foundation

struct RouteWeatherResult: Sendable {
    let forecasts: [WaypointForecast]
    let alerts: [WeatherAlert]
    let alertCheckFailed: Bool
    let departureComparisons: [DepartureComparison]
}

protocol WeatherProviding: Sendable {
    func fetchRouteWeather(
        waypoints: [RouteWaypoint],
        departureDate: Date,
        totalDuration: TimeInterval
    ) async throws -> RouteWeatherResult
}
