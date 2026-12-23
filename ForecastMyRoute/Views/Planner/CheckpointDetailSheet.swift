import SwiftUI

struct CheckpointDetailSheet: View {
    let forecast: WaypointForecast

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Weather Hero Card
                    BSCard(headerTitle: "Forecast at ETA · \(settings.formatDayAndTime(forecast.waypoint.eta))", headerIcon: "clock.fill") {
                        HStack(spacing: 16) {
                            Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                .symbolRenderingMode(.multicolor)
                                .font(.system(size: 48))

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(settings.formatTemperature(forecast.temperatureCelsius))
                                        .font(.system(size: 36, weight: .bold))
                                        .foregroundStyle(BSColor.bodyText)

                                    BSBadge(
                                        text: forecast.effectiveSeverity.label,
                                        icon: forecast.effectiveSeverity.badgeIcon,
                                        variant: forecast.effectiveSeverity.bsVariant
                                    )
                                }

                                Text(forecast.condition.title)
                                    .font(.headline)
                                    .foregroundStyle(BSColor.bodyText)

                                Text("Feels like \(settings.formatTemperature(forecast.apparentTemperatureCelsius))")
                                    .font(.caption)
                                    .foregroundStyle(BSColor.mutedText)
                            }

                            Spacer()
                        }
                        .padding(14)
                    }

                    if let advisory = forecast.roadAdvisory {
                        BSAlertBanner(
                            variant: forecast.effectiveSeverity.bsVariant,
                            title: "Driving Advisory",
                            message: advisory,
                            icon: forecast.effectiveSeverity.badgeIcon
                        )
                    }

                    // 2x2 Bootstrap Metric Cards
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        metricCard(
                            title: "Precipitation",
                            value: "\(forecast.precipitationProbability)%",
                            subtitle: String(format: "%.1f mm/hr", forecast.precipitationMM),
                            icon: "drop.fill",
                            tint: BSColor.primary
                        )

                        metricCard(
                            title: "Wind",
                            value: settings.formatWindSpeed(kmh: forecast.windSpeedKmh),
                            subtitle: "Gusts \(settings.formatWindSpeed(kmh: forecast.windGustsKmh))",
                            icon: "wind",
                            tint: BSColor.success
                        )

                        metricCard(
                            title: "Visibility",
                            value: formattedVisibility,
                            subtitle: "Road sightline",
                            icon: "eye.fill",
                            tint: BSColor.indigo
                        )

                        metricCard(
                            title: "Route Progress",
                            value: settings.formatDistance(forecast.waypoint.distanceFromStartMeters),
                            subtitle: "Elapsed \(settings.formatDuration(forecast.waypoint.expectedTravelTimeSeconds))",
                            icon: "road.lanes",
                            tint: BSColor.secondary
                        )
                    }

                    if !forecast.alerts.isEmpty {
                        BSCard(headerTitle: "Active Weather Alerts", headerIcon: "exclamationmark.triangle.fill") {
                            VStack(spacing: 10) {
                                ForEach(forecast.alerts) { alert in
                                    BSAlertBanner(
                                        variant: alert.severity.bsVariant,
                                        title: "\(alert.event) (\(alert.severity.rawValue.uppercased()))",
                                        message: alert.headline,
                                        icon: "exclamationmark.octagon.fill"
                                    )
                                }
                            }
                            .padding(12)
                        }
                    }

                    AppleWeatherAttributionView()
                }
                .padding(14)
            }
            .background(BSColor.tertiaryBackground)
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
                .foregroundStyle(BSColor.bodyText)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(BSColor.mutedText)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BSColor.bodyBackground)
        .clipShape(RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous)
                .stroke(BSColor.border, lineWidth: 1)
        )
    }
}
