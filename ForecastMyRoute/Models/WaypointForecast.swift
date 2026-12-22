import Foundation

struct WaypointForecast: Identifiable, Hashable, Sendable {
    var id: UUID { waypoint.id }
    let waypoint: RouteWaypoint
    let temperatureCelsius: Double
    let apparentTemperatureCelsius: Double
    let precipitationProbability: Int
    let precipitationMM: Double
    let windSpeedKmh: Double
    let windGustsKmh: Double
    let visibilityMeters: Double?
    let weatherCode: Int
    let isDay: Bool
    let alerts: [WeatherAlert]

    var condition: WeatherCondition {
        WeatherCondition(wmoCode: weatherCode)
    }

    var effectiveSeverity: WeatherSeverity {
        var severity = condition.baseSeverity

        if alerts.contains(where: { $0.severity >= .severe }) {
            return .severe
        }
        if alerts.contains(where: { $0.severity == .moderate }) {
            severity = max(severity, .caution)
        }
        if windGustsKmh >= 65 || windSpeedKmh >= 50 {
            severity = max(severity, .severe)
        } else if windGustsKmh >= 45 || windSpeedKmh >= 35 {
            severity = max(severity, .caution)
        }
        if let visibilityMeters, visibilityMeters < 1000 {
            severity = max(severity, .severe)
        } else if let visibilityMeters, visibilityMeters < 3000 {
            severity = max(severity, .caution)
        }
        if precipitationMM >= 5.0 {
            severity = max(severity, .severe)
        } else if precipitationProbability >= 60 || precipitationMM >= 1.0 {
            severity = max(severity, .caution)
        }

        return severity
    }

    var roadAdvisory: String? {
        if let firstSevere = alerts.first(where: { $0.severity >= .moderate }) {
            return "\(firstSevere.event): \(firstSevere.headline)"
        }
        if windGustsKmh >= 55 {
            return "Strong crosswind gusts expected — keep both hands on the wheel."
        }
        if let visibilityMeters, visibilityMeters < 1500 {
            return "Low visibility (\(Int(visibilityMeters)) m) — use low-beam headlights."
        }
        return condition.roadAdvisory
    }
}
