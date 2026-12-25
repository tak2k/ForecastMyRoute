import Foundation

/// The National Weather Service's own hourly forecast, for the US and its territories.
struct NWSForecastService: Sendable {
    enum Failure: Error {
        /// The Weather Service doesn't forecast for this place.
        case notCovered
        case unavailable
    }

    var session: URLSession = .shared

    private struct Point: Decodable {
        struct Properties: Decodable { let forecastHourly: URL }
        let properties: Properties
    }

    private struct Forecast: Decodable {
        struct Properties: Decodable { let periods: [Period] }
        struct Period: Decodable {
            struct Chance: Decodable { let value: Double? }
            let startTime: String
            let temperature: Double
            let temperatureUnit: String
            let probabilityOfPrecipitation: Chance?
        }
        let properties: Properties
    }

    func fetchHours(at coordinate: Coordinate) async throws -> [ComparableHour] {
        let place = String(format: "%.4f,%.4f", coordinate.latitude, coordinate.longitude)
        guard let url = URL(string: "https://api.weather.gov/points/\(place)") else { throw Failure.unavailable }
        let point = try JSONDecoder().decode(Point.self, from: await get(url))
        return try Self.parse(await get(point.properties.forecastHourly))
    }

    static func parse(_ data: Data) throws -> [ComparableHour] {
        let formatter = ISO8601DateFormatter()
        return try JSONDecoder().decode(Forecast.self, from: data).properties.periods.compactMap { period in
            guard let date = formatter.date(from: period.startTime) else { return nil }
            return ComparableHour(
                date: date,
                temperatureCelsius: period.temperatureUnit == "C" ? period.temperature : (period.temperature - 32) * 5 / 9,
                precipitationProbability: Int((period.probabilityOfPrecipitation?.value ?? 0).rounded())
            )
        }
    }

    private func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.setValue("SkylineForecast/1.0 (iOS; forecast)", forHTTPHeaderField: "User-Agent")

        // The service sometimes answers with a server error that a second try gets past.
        for attempt in 1...2 {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 200 { return data }
            if status == 404 || status == 400 { throw Failure.notCovered }
            if attempt == 1 { try await Task.sleep(for: .seconds(1)) }
        }
        throw Failure.unavailable
    }
}
