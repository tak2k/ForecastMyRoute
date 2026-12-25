import SwiftUI

/// Apple's forecast beside the National Weather Service's. They're never averaged, because that
/// would hide it when they disagree.
struct CompareForecastsCard: View {
    let weather: LocalWeather
    let coordinate: Coordinate

    private struct LoadKey: Equatable {
        let fetchedAt: Date
        let attempt: Int
    }

    @Environment(AppSettings.self) private var settings
    @State private var comparison: ForecastComparison?
    @State private var failed = false
    @State private var isNotCovered = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if !isNotCovered {
                BSCard(headerTitle: "Compare Forecasts", headerIcon: "arrow.left.arrow.right") {
                    VStack(alignment: .leading, spacing: 12) {
                        if let comparison, !comparison.rows.isEmpty {
                            table(comparison)
                        } else if failed || comparison != nil {
                            Text("The National Weather Service forecast isn't available right now.")
                                .font(.subheadline)
                                .foregroundStyle(BSColor.mutedText)
                            Button("Try Again") { attempt += 1 }
                                .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))
                        } else {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
            }
        }
        .task(id: LoadKey(fetchedAt: weather.fetchedAt, attempt: attempt)) { await load() }
    }

    private func load() async {
        failed = false
        do {
            let hours = try await NWSForecastService().fetchHours(at: coordinate)
            comparison = ForecastComparison(apple: weather, weatherService: hours)
        } catch NWSForecastService.Failure.notCovered {
            isNotCovered = true
        } catch {
            if Task.isCancelled { return }
            // An older comparison wouldn't match the forecast above anymore.
            comparison = nil
            failed = true
        }
    }

    @ViewBuilder
    private func table(_ comparison: ForecastComparison) -> some View {
        let differing = comparison.rows.filter(\.differs).count

        Text(differing == 0
            ? "The two forecasts mostly agree."
            : "The forecasts differ where highlighted, so plans for those times are less certain.")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BSColor.bodyText)

        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
            GridRow {
                Text("")
                Text("Apple Weather")
                Text("Weather Service")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(BSColor.mutedText)

            ForEach(comparison.rows) { row in
                Divider().overlay(BSColor.border)
                GridRow {
                    Text(row.day.map { settings.formatWeekday($0, in: weather.timeZone) } ?? "Next 24 hr")
                        .font(.subheadline.weight(.semibold))
                    values(row.apple, highlighted: row.differs)
                    values(row.weatherService, highlighted: row.differs)
                }
                .foregroundStyle(BSColor.bodyText)
            }
        }

        Text("High / low, and the chance of rain or snow. Source for the second forecast: National Weather Service.")
            .font(.caption2)
            .foregroundStyle(BSColor.mutedText)
    }

    private func values(_ values: ForecastComparison.Values, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(settings.formatTemperature(values.highCelsius)) / \(settings.formatTemperature(values.lowCelsius))")
                .font(.subheadline.weight(.semibold))
            Label("\(values.rainChance)%", systemImage: "umbrella.fill")
                .font(.caption)
                .foregroundStyle(BSColor.mutedText)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            highlighted ? BSColor.warning.opacity(0.18) : .clear,
            in: RoundedRectangle(cornerRadius: BSRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityHint(highlighted ? "The forecasts differ" : "")
    }
}
