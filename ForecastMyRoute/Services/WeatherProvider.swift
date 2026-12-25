import Foundation

struct RouteWeatherResult: Sendable {
    let forecasts: [WaypointForecast]
    let alerts: [WeatherAlert]
    let alertCheckFailed: Bool
    let departureComparisons: [DepartureComparison]
}

protocol LocalWeatherProviding: Sendable {
    func fetchLocalWeather(at coordinate: Coordinate) async throws -> LocalWeather
    func fetchHours(at coordinate: Coordinate, from start: Date, to end: Date) async throws -> [HourlyConditions]
}

protocol WeatherProviding: Sendable {
    func fetchRouteWeather(
        waypoints: [RouteWaypoint],
        departureDate: Date,
        totalDuration: TimeInterval
    ) async throws -> RouteWeatherResult
}
