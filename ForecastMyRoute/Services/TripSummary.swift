import Foundation

/// The text sent when someone shares their drive.
enum TripSummary {
    static func text(for plan: RoutePlan, settings: AppSettings) -> String {
        var lines = [
            "Driving from \(plan.origin.displayTitle) to \(plan.destination.displayTitle)",
            "Leaving \(day(plan.departureDate)), arriving about \(day(plan.arrivalDate))",
            "\(settings.formatDistance(plan.totalDistanceMeters)), \(settings.formatDuration(plan.expectedTravelTimeSeconds)) of driving"
        ]

        if !plan.stops.isEmpty {
            lines.append("")
            lines.append("Stops:")
            for stop in plan.stops {
                lines.append("• \(stop.name), about \(day(plan.arrival(atDistance: stop.distanceAlongRouteMeters)))")
            }
        }

        if !plan.forecasts.isEmpty {
            lines.append("")
            lines.append("Weather on the way:")
            for forecast in highlights(of: plan.forecasts) {
                lines.append(
                    "• \(forecast.waypoint.localityName), \(day(forecast.waypoint.eta)): "
                        + "\(settings.formatTemperature(forecast.temperatureCelsius)), \(forecast.condition.title), "
                        + "\(forecast.precipitationProbability)% chance of rain or snow"
                )
            }
        }

        if !plan.alerts.isEmpty {
            let names = plan.alerts.map(\.event).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            lines.append("")
            lines.append("Weather alerts on the way: \(names.joined(separator: ", "))")
        } else if plan.alertCheckFailed {
            lines.append("")
            lines.append("Weather alerts couldn't all be checked.")
        }

        lines.append("")
        lines.append("From SkylineForecast. Weather data: Apple Weather, https://weatherkit.apple.com/legal-attribution.html")
        return lines.joined(separator: "\n")
    }

    /// The start, the end and the worst weather between them, in driving order.
    static func highlights(of forecasts: [WaypointForecast]) -> [WaypointForecast] {
        guard forecasts.count > 3 else { return forecasts }
        let middle = forecasts.dropFirst().dropLast().sorted {
            ($0.effectiveSeverity, $0.precipitationProbability) > ($1.effectiveSeverity, $1.precipitationProbability)
        }
        let kept = Set([forecasts[0].id, forecasts[forecasts.count - 1].id] + middle.prefix(2).map(\.id))
        return forecasts.filter { kept.contains($0.id) }
    }

    private static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }
}
