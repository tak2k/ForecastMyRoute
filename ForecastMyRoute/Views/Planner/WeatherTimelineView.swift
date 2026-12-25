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
                            // Vertical route progress spine
                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(index == 0 ? Color.clear : forecast.effectiveSeverity.color.opacity(0.65))
                                    .frame(width: 3, height: 12)

                                ZStack {
                                    RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous)
                                        .fill(forecast.effectiveSeverity.color)
                                        .frame(width: 14, height: 14)
                                    if forecast.waypoint.isOrigin || forecast.waypoint.isDestination {
                                        Circle()
                                            .fill(.white)
                                            .frame(width: 5, height: 5)
                                    }
                                }

                                Rectangle()
                                    .fill(index == plan.forecasts.count - 1 ? Color.clear : forecast.effectiveSeverity.color.opacity(0.65))
                                    .frame(width: 3)
                                    .frame(minHeight: 40)
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .center, spacing: 6) {
                                    Text(forecast.waypoint.localityName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(BSColor.bodyText)
                                        .lineLimit(1)

                                    Spacer()

                                    BSBadge(
                                        text: settings.formatDayAndTime(forecast.waypoint.eta),
                                        variant: .light,
                                        subtle: false,
                                        pill: false
                                    )
                                }

                                HStack(spacing: 10) {
                                    Image(systemName: forecast.condition.sfSymbol(isDay: forecast.isDay))
                                        .symbolRenderingMode(.multicolor)
                                        .font(.title3)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(forecast.condition.title)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(BSColor.bodyText)

                                        HStack(spacing: 8) {
                                            Label("\(forecast.precipitationProbability)%", systemImage: "drop.fill")
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(forecast.precipitationProbability >= 40 ? BSColor.primary : BSColor.mutedText)

                                            Label(settings.formatWindSpeed(kmh: forecast.windSpeedKmh), systemImage: "wind")
                                                .font(.caption2)
                                                .foregroundStyle(BSColor.mutedText)

                                            if !forecast.waypoint.isOrigin {
                                                Text(settings.formatDistance(forecast.waypoint.distanceFromStartMeters))
                                                    .font(.caption2)
                                                    .foregroundStyle(BSColor.mutedText)
                                            }
                                        }
                                    }

                                    Spacer()

                                    Text(settings.formatTemperature(forecast.temperatureCelsius))
                                        .font(.title3.weight(.bold).monospacedDigit())
                                        .foregroundStyle(BSColor.bodyText)
                                }

                                if let advisory = forecast.roadAdvisory {
                                    HStack(spacing: 5) {
                                        Image(systemName: forecast.effectiveSeverity.badgeIcon)
                                            .font(.caption2)
                                        Text(advisory)
                                            .font(.caption2.weight(.medium))
                                            .lineLimit(2)
                                    }
                                    .foregroundStyle(forecast.effectiveSeverity.bsVariant.subtleForeground)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        forecast.effectiveSeverity.bsVariant.subtleBackground,
                                        in: RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous)
                                            .stroke(forecast.effectiveSeverity.bsVariant.subtleBorder, lineWidth: 1)
                                    )
                                }
                            }
                            .padding(.vertical, 10)
                        }
                        .padding(.horizontal, 14)
                        .background(BSColor.bodyBackground)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < plan.forecasts.count - 1 {
                        Divider().overlay(BSColor.border)
                    }
                }
            }
        }
    }
}
