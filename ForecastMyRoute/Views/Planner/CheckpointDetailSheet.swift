import SwiftUI

struct CheckpointDetailSheet: View {
    let forecast: WaypointForecast

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Hero weather header
                    HStack(spacing: 16) {
                        Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 52))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(settings.formatTemperature(forecast.temperatureCelsius))
                                .font(.system(size: 40, weight: .bold, design: .rounded))

                            Text(forecast.condition.title)
                                .font(.headline)

                            Text("Feels like \(settings.formatTemperature(forecast.apparentTemperatureCelsius)) • ETA \(settings.formatDayAndTime(forecast.waypoint.eta))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                    .padding(16)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    if let advisory = forecast.roadAdvisory {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: forecast.effectiveSeverity.badgeIcon)
                                .foregroundStyle(forecast.effectiveSeverity.color)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Driving Advisory")
                                    .font(.subheadline.weight(.bold))
                                Text(advisory)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(forecast.effectiveSeverity.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Weather metrics grid
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        metricCard(
                            title: "Precipitation",
                            value: "\(forecast.precipitationProbability)%",
                            subtitle: String(format: "%.1f mm/hr", forecast.precipitationMM),
                            icon: "drop.fill",
                            tint: .cyan
                        )

                        metricCard(
                            title: "Wind",
                            value: settings.formatWindSpeed(kmh: forecast.windSpeedKmh),
                            subtitle: "Gusts \(settings.formatWindSpeed(kmh: forecast.windGustsKmh))",
                            icon: "wind",
                            tint: .teal
                        )

                        metricCard(
                            title: "Visibility",
                            value: formattedVisibility,
                            subtitle: "Road sightline",
                            icon: "eye.fill",
                            tint: .indigo
                        )

                        metricCard(
                            title: "Route Progress",
                            value: settings.formatDistance(forecast.waypoint.distanceFromStartMeters),
                            subtitle: "Elapsed \(settings.formatDuration(forecast.waypoint.expectedTravelTimeSeconds))",
                            icon: "road.lanes",
                            tint: .blue
                        )
                    }

                    if !forecast.alerts.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Active Weather Alerts")
                                .font(.headline)

                            ForEach(forecast.alerts) { alert in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(alert.event)
                                            .font(.subheadline.weight(.bold))
                                        Spacer()
                                        Text(alert.severity.rawValue.uppercased())
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(alert.severity.color, in: Capsule())
                                    }

                                    Text(alert.headline)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .background(alert.severity.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle(forecast.waypoint.localityName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var formattedVisibility: String {
        guard let meters = forecast.visibilityMeters else { return "Good" }
        return settings.formatDistance(meters)
    }

    private func metricCard(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)

            Text(value)
                .font(.title3.weight(.bold))

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
