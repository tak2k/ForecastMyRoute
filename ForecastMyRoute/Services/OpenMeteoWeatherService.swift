import Foundation

enum WeatherServiceError: LocalizedError {
    case invalidURL
    case badResponse(Int)
    case emptyWaypoints
    case mismatchedResponseCount

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Could not build the weather request."
        case .badResponse(let code):
            return "Weather service returned an error (HTTP \(code))."
        case .emptyWaypoints:
            return "No route points were available for weather forecasting."
        case .mismatchedResponseCount:
            return "Received incomplete weather data for the route."
        }
    }
}

struct OpenMeteoWeatherService: WeatherProviding {
    private let session: URLSession
    private let alertService: NWSAlertService

    init(
        session: URLSession = .shared,
        alertService: NWSAlertService = NWSAlertService()
    ) {
        self.session = session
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

        let url = try buildBatchURL(for: waypoints)
        let driveEnd = departureDate.addingTimeInterval(totalDuration)

        async let weatherDataTask: (Data, URLResponse) = session.data(from: url)
        async let alertsTask = alertService.fetchAlerts(
            for: waypoints,
            driveStart: departureDate,
            driveEnd: driveEnd
        )

        let (data, response) = try await weatherDataTask
        guard let http = response as? HTTPURLResponse else {
            throw WeatherServiceError.badResponse(0)
        }
        guard (200...299).contains(http.statusCode) else {
            throw WeatherServiceError.badResponse(http.statusCode)
        }

        let locationResponses = try Self.decodeLocationResponses(from: data)
        guard locationResponses.count == waypoints.count else {
            throw WeatherServiceError.mismatchedResponseCount
        }

        let alerts = await alertsTask
        let forecasts = Self.buildForecasts(
            waypoints: waypoints,
            responses: locationResponses,
            departureOffsetSeconds: 0,
            alerts: alerts
        )

        let comparisons = Self.buildDepartureComparisons(
            waypoints: waypoints,
            responses: locationResponses,
            baseDeparture: departureDate,
            totalDuration: totalDuration,
            offsetsHours: [0, 1, 2, 3, 6, 12, 24]
        )

        return RouteWeatherResult(
            forecasts: forecasts,
            alerts: alerts,
            departureComparisons: comparisons
        )
    }

    private func buildBatchURL(for waypoints: [RouteWaypoint]) throws -> URL {
        let latitudes = waypoints.map { String(format: "%.4f", $0.coordinate.latitude) }.joined(separator: ",")
        let longitudes = waypoints.map { String(format: "%.4f", $0.coordinate.longitude) }.joined(separator: ",")

        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: latitudes),
            URLQueryItem(name: "longitude", value: longitudes),
            URLQueryItem(
                name: "hourly",
                value: "temperature_2m,apparent_temperature,precipitation_probability,precipitation,weather_code,wind_speed_10m,wind_gusts_10m,visibility,is_day"
            ),
            URLQueryItem(name: "timezone", value: "GMT"),
            URLQueryItem(name: "forecast_days", value: "7")
        ]

        guard let url = components?.url else {
            throw WeatherServiceError.invalidURL
        }
        return url
    }

    static func decodeLocationResponses(from data: Data) throws -> [OpenMeteoLocationResponse] {
        let decoder = JSONDecoder()
        if let array = try? decoder.decode([OpenMeteoLocationResponse].self, from: data) {
            return array
        }
        let single = try decoder.decode(OpenMeteoLocationResponse.self, from: data)
        return [single]
    }

    static func buildForecasts(
        waypoints: [RouteWaypoint],
        responses: [OpenMeteoLocationResponse],
        departureOffsetSeconds: TimeInterval,
        alerts: [WeatherAlert]
    ) -> [WaypointForecast] {
        let parsedDatesCache: [[Date]] = responses.map { parseOpenMeteoDates($0.hourly.time) }

        return zip(waypoints.indices, waypoints).map { idx, waypoint in
            let response = responses[idx]
            let hourly = response.hourly
            let dates = parsedDatesCache[idx]
            let shiftedETA = waypoint.eta.addingTimeInterval(departureOffsetSeconds)
            let hourIndex = nearestHourIndex(for: shiftedETA, in: dates)

            let shiftedWaypoint = RouteWaypoint(
                id: waypoint.id,
                index: waypoint.index,
                coordinate: waypoint.coordinate,
                distanceFromStartMeters: waypoint.distanceFromStartMeters,
                expectedTravelTimeSeconds: waypoint.expectedTravelTimeSeconds,
                eta: shiftedETA,
                localityName: waypoint.localityName,
                isOrigin: waypoint.isOrigin,
                isDestination: waypoint.isDestination
            )

            let relevantAlerts = alerts.filter {
                $0.overlaps(
                    start: shiftedETA.addingTimeInterval(-1800),
                    end: shiftedETA.addingTimeInterval(1800)
                )
            }

            return WaypointForecast(
                waypoint: shiftedWaypoint,
                temperatureCelsius: hourly.temperature2m.safeValue(at: hourIndex) ?? 15.0,
                apparentTemperatureCelsius: hourly.apparentTemperature?.safeValue(at: hourIndex)
                    ?? hourly.temperature2m.safeValue(at: hourIndex) ?? 15.0,
                precipitationProbability: hourly.precipitationProbability?.safeValue(at: hourIndex) ?? 0,
                precipitationMM: hourly.precipitation?.safeValue(at: hourIndex) ?? 0.0,
                windSpeedKmh: hourly.windSpeed10m?.safeValue(at: hourIndex) ?? 0.0,
                windGustsKmh: hourly.windGusts10m?.safeValue(at: hourIndex) ?? 0.0,
                visibilityMeters: hourly.visibility?.safeValue(at: hourIndex),
                weatherCode: hourly.weatherCode?.safeValue(at: hourIndex) ?? 0,
                isDay: (hourly.isDay?.safeValue(at: hourIndex) ?? 1) == 1,
                alerts: relevantAlerts
            )
        }
    }

    static func buildDepartureComparisons(
        waypoints: [RouteWaypoint],
        responses: [OpenMeteoLocationResponse],
        baseDeparture: Date,
        totalDuration: TimeInterval,
        offsetsHours: [Int]
    ) -> [DepartureComparison] {
        offsetsHours.compactMap { offsetHours in
            let offsetSeconds = TimeInterval(offsetHours) * 3600.0
            let shiftedForecasts = buildForecasts(
                waypoints: waypoints,
                responses: responses,
                departureOffsetSeconds: offsetSeconds,
                alerts: []
            )
            guard !shiftedForecasts.isEmpty else { return nil }

            let score = computeSafetyScore(for: shiftedForecasts)
            let worstSeverity = shiftedForecasts.map(\.effectiveSeverity).max() ?? .clear
            let maxPrecip = shiftedForecasts.map(\.precipitationProbability).max() ?? 0
            let minTemp = shiftedForecasts.map(\.temperatureCelsius).min() ?? 0
            let maxTemp = shiftedForecasts.map(\.temperatureCelsius).max() ?? 0

            let worstForecast = shiftedForecasts.max { lhs, rhs in
                if lhs.effectiveSeverity != rhs.effectiveSeverity {
                    return lhs.effectiveSeverity < rhs.effectiveSeverity
                }
                return lhs.precipitationProbability < rhs.precipitationProbability
            }
            let dominantCondition = worstForecast?.condition ?? .clearSky
            let departure = baseDeparture.addingTimeInterval(offsetSeconds)
            let arrival = departure.addingTimeInterval(totalDuration)

            let summary: String
            switch worstSeverity {
            case .clear:
                summary = "Clear roads throughout the drive"
            case .moderate:
                summary = "Mostly fair conditions en route"
            case .caution:
                summary = "\(dominantCondition.title) expected (up to \(maxPrecip)% precip)"
            case .severe:
                summary = "\(dominantCondition.title) hazard along part of the route"
            }

            return DepartureComparison(
                offsetHours: offsetHours,
                departureDate: departure,
                arrivalDate: arrival,
                safetyScore: score,
                worstSeverity: worstSeverity,
                maxPrecipitationProbability: maxPrecip,
                minTempCelsius: minTemp,
                maxTempCelsius: maxTemp,
                dominantCondition: dominantCondition,
                summary: summary
            )
        }
    }

    static func computeSafetyScore(for forecasts: [WaypointForecast]) -> Int {
        guard !forecasts.isEmpty else { return 100 }

        var totalPenalty = 0.0
        for forecast in forecasts {
            var penalty = 0.0
            switch forecast.effectiveSeverity {
            case .clear: penalty += 0
            case .moderate: penalty += 6
            case .caution: penalty += 24
            case .severe: penalty += 52
            }

            penalty += Double(forecast.precipitationProbability) * 0.22
            penalty += min(25.0, forecast.precipitationMM * 4.5)
            if forecast.windGustsKmh > 40 {
                penalty += min(20.0, (forecast.windGustsKmh - 40) * 0.6)
            }
            if let vis = forecast.visibilityMeters, vis < 3000 {
                penalty += min(20.0, (3000 - vis) / 150.0)
            }
            totalPenalty += penalty
        }

        let avgPenalty = totalPenalty / Double(forecasts.count)
        let worstPenalty: Double = forecasts.contains(where: { $0.effectiveSeverity == .severe }) ? 15.0 : 0.0
        let rawScore = Int((100.0 - avgPenalty - worstPenalty).rounded())
        return min(100, max(5, rawScore))
    }

    static func parseOpenMeteoDates(_ isoStrings: [String]) -> [Date] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return isoStrings.compactMap { formatter.date(from: $0) }
    }

    static func nearestHourIndex(for target: Date, in dates: [Date]) -> Int {
        guard !dates.isEmpty else { return 0 }
        var bestIndex = 0
        var bestDiff = abs(dates[0].timeIntervalSince(target))
        for idx in 1..<dates.count {
            let diff = abs(dates[idx].timeIntervalSince(target))
            if diff < bestDiff {
                bestDiff = diff
                bestIndex = idx
            }
        }
        return bestIndex
    }
}

struct OpenMeteoLocationResponse: Decodable, Sendable {
    let latitude: Double
    let longitude: Double
    let hourly: OpenMeteoHourly
}

struct OpenMeteoHourly: Decodable, Sendable {
    let time: [String]
    let temperature2m: [Double?]
    let apparentTemperature: [Double?]?
    let precipitationProbability: [Int?]?
    let precipitation: [Double?]?
    let weatherCode: [Int?]?
    let windSpeed10m: [Double?]?
    let windGusts10m: [Double?]?
    let visibility: [Double?]?
    let isDay: [Int?]?

    enum CodingKeys: String, CodingKey {
        case time
        case temperature2m = "temperature_2m"
        case apparentTemperature = "apparent_temperature"
        case precipitationProbability = "precipitation_probability"
        case precipitation
        case weatherCode = "weather_code"
        case windSpeed10m = "wind_speed_10m"
        case windGusts10m = "wind_gusts_10m"
        case visibility
        case isDay = "is_day"
    }
}

private extension Array {
    func safeValue<T>(at index: Int) -> T? where Element == T? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}
