import SwiftUI

struct WeatherTimelineView: View {
    let plan: RoutePlan

    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(plan.forecasts.enumerated()), id: \.element.id) { index, forecast in
                    Button {
                        viewModel.selectedForecast = forecast
                        viewModel.focusOn(coordinate: forecast.waypoint.coordinate, spanDelta: 0.25)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            // Vertical route spine
                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(index == 0 ? Color.clear : forecast.effectiveSeverity.color.opacity(0.6))
                                    .frame(width: 3, height: 12)

                                ZStack {
                                    Circle()
                                        .fill(forecast.effectiveSeverity.color)
                                        .frame(width: 14, height: 14)
                                    if forecast.waypoint.isOrigin || forecast.waypoint.isDestination {
                                        Circle()
                                            .fill(.white)
                                            .frame(width: 6, height: 6)
                                    }
                                }

                                Rectangle()
                                    .fill(index == plan.forecasts.count - 1 ? Color.clear : forecast.effectiveSeverity.color.opacity(0.6))
                                    .frame(width: 3)
                                    .frame(minHeight: 42)
                            }

                            // Checkpoint card content
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(forecast.waypoint.localityName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    Spacer()

                                    Text(settings.formatTime(forecast.waypoint.eta))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }

                                HStack(spacing: 10) {
                                    Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                        .symbolRenderingMode(.multicolor)
                                        .font(.title3)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(forecast.condition.title)
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.primary)

                                        HStack(spacing: 8) {
                                            Label("\(forecast.precipitationProbability)%", systemImage: "drop.fill")
                                                .font(.caption2)
                                                .foregroundStyle(forecast.precipitationProbability >= 40 ? .cyan : .secondary)

                                            Label(settings.formatWindSpeed(kmh: forecast.windSpeedKmh), systemImage: "wind")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)

                                            if !forecast.waypoint.isOrigin {
                                                Text(settings.formatDistance(forecast.waypoint.distanceFromStartMeters))
                                                    .font(.caption2)
                                                    .foregroundStyle(.tertiary)
                                            }
                                        }
                                    }

                                    Spacer()

                                    Text(settings.formatTemperature(forecast.temperatureCelsius))
                                        .font(.title3.weight(.bold).monospacedDigit())
                                        .foregroundStyle(.primary)
                                }

                                if let advisory = forecast.roadAdvisory {
                                    Text(advisory)
                                        .font(.caption2)
                                        .foregroundStyle(forecast.effectiveSeverity == .severe ? .red : .orange)
                                        .lineLimit(2)
                                        .padding(.top, 2)
                                }
                            }
                            .padding(.vertical, 8)
                            .padding(.trailing, 4)
                        }
                        .padding(.horizontal, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < plan.forecasts.count - 1 {
                        Divider()
                            .padding(.leading, 40)
                    }
                }
            }
            .padding(.bottom, 12)
        }
    }
}
