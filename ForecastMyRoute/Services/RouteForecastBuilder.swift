import Foundation

/// One hour of forecast at one place, independent of which weather service it came from.
struct HourlyConditions: Hashable, Sendable {
    let date: Date
    let temperatureCelsius: Double
    let apparentTemperatureCelsius: Double
    let precipitationProbability: Int
    let precipitationMM: Double
    let windSpeedKmh: Double
    let windGustsKmh: Double
    let visibilityMeters: Double?
    let condition: WeatherCondition
    let isDay: Bool
}

/// Turns hourly forecasts at each checkpoint into arrival-time forecasts and departure comparisons.
enum RouteForecastBuilder {
    /// Every alert the drive passes through, listed once each with the most severe first.
    static func uniqueAlerts(in forecasts: [WaypointForecast]) -> [WeatherAlert] {
        var seenIDs = Set<String>()
        return forecasts
            .flatMap(\.alerts)
            .filter { seenIDs.insert($0.id).inserted }
            .sorted { $0.severity > $1.severity }
    }

    /// Returns nil when any checkpoint has no forecast for its arrival time.
    static func buildForecasts(
        waypoints: [RouteWaypoint],
        hourly: [[HourlyConditions]],
        departureOffsetSeconds: TimeInterval,
        alertsByWaypointID: [UUID: [WeatherAlert]]
    ) -> [WaypointForecast]? {
        guard waypoints.count == hourly.count else { return nil }

        var forecasts: [WaypointForecast] = []
        forecasts.reserveCapacity(waypoints.count)

        for (waypoint, hours) in zip(waypoints, hourly) {
            let shiftedETA = waypoint.eta.addingTimeInterval(departureOffsetSeconds)
            guard let hourIndex = nearestHourIndex(for: shiftedETA, in: hours.map(\.date)) else {
                return nil
            }
            let hour = hours[hourIndex]

            let shiftedWaypoint = RouteWaypoint(
                id: waypoint.id,
                index: waypoint.index,
                coordinate: waypoint.coordinate,
                distanceFromStartMeters: waypoint.distanceFromStartMeters,
                expectedTravelTimeSeconds: waypoint.expectedTravelTimeSeconds,
                eta: shiftedETA,
                localityName: waypoint.localityName,
                stateCode: waypoint.stateCode,
                isOrigin: waypoint.isOrigin,
                isDestination: waypoint.isDestination
            )

            let relevantAlerts = (alertsByWaypointID[waypoint.id] ?? []).filter {
                $0.overlaps(
                    start: shiftedETA.addingTimeInterval(-1800),
                    end: shiftedETA.addingTimeInterval(1800)
                )
            }

            forecasts.append(WaypointForecast(
                waypoint: shiftedWaypoint,
                temperatureCelsius: hour.temperatureCelsius,
                apparentTemperatureCelsius: hour.apparentTemperatureCelsius,
                precipitationProbability: hour.precipitationProbability,
                precipitationMM: hour.precipitationMM,
                windSpeedKmh: hour.windSpeedKmh,
                windGustsKmh: hour.windGustsKmh,
                visibilityMeters: hour.visibilityMeters,
                condition: hour.condition,
                isDay: hour.isDay,
                alerts: relevantAlerts
            ))
        }

        return forecasts
    }

    static func buildDepartureComparisons(
        waypoints: [RouteWaypoint],
        hourly: [[HourlyConditions]],
        baseDeparture: Date,
        totalDuration: TimeInterval,
        offsetsHours: [Int],
        alertsByWaypointID: [UUID: [WeatherAlert]] = [:]
    ) -> [DepartureComparison] {
        offsetsHours.compactMap { offsetHours in
            let offsetSeconds = TimeInterval(offsetHours) * 3600.0
            // Skip departure times the forecast doesn't fully cover instead of guessing.
            guard let shiftedForecasts = buildForecasts(
                waypoints: waypoints,
                hourly: hourly,
                departureOffsetSeconds: offsetSeconds,
                alertsByWaypointID: alertsByWaypointID
            ), !shiftedForecasts.isEmpty else { return nil }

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

            let topAlert = uniqueAlerts(in: shiftedForecasts).first { $0.severity >= .moderate }

            let summary: String
            switch worstSeverity {
            case .caution, .severe:
                if let topAlert {
                    summary = "\(topAlert.event) along part of the route"
                } else if worstSeverity == .caution {
                    summary = "\(dominantCondition.title) expected (up to \(maxPrecip)% precip)"
                } else {
                    summary = "\(dominantCondition.title) hazard along part of the route"
                }
            case .clear:
                summary = "Clear roads throughout the drive"
            case .moderate:
                summary = "Mostly fair conditions en route"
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

    /// Returns nil when `target` is more than an hour outside the available forecast.
    static func nearestHourIndex(for target: Date, in dates: [Date]) -> Int? {
        guard let bestIndex = dates.indices.min(by: {
            abs(dates[$0].timeIntervalSince(target)) < abs(dates[$1].timeIntervalSince(target))
        }) else { return nil }
        return abs(dates[bestIndex].timeIntervalSince(target)) <= 3600 ? bestIndex : nil
    }
}
