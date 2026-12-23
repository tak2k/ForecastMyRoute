import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(RoutePlannerViewModel.self) private var viewModel

    private let detourOptions: [Double] = [1.0, 3.0, 5.0, 10.0]
    private let checkpointIntervals: [Int] = [30, 45, 60]

    var body: some View {
        VStack(spacing: 0) {
            // Bootstrap Dark Navbar
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape.fill")
                        .foregroundStyle(BSColor.primary)
                    Text("Settings")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                BSBadge(text: "v\(appVersionString)", variant: .secondary, pill: false)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(BSColor.navbarBackground)

            ScrollView {
                VStack(spacing: 14) {
                    // Units Card
                    BSCard(headerTitle: "Measurement Units", headerIcon: "ruler.fill") {
                        VStack(alignment: .leading, spacing: 14) {
                            settingGroup(title: "Temperature") {
                                bootstrapButtonGroup(
                                    options: TemperatureUnit.allCases,
                                    selected: settings.temperatureUnit,
                                    label: { $0.title }
                                ) { unit in
                                    settings.temperatureUnit = unit
                                }
                            }

                            Divider().overlay(BSColor.border)

                            settingGroup(title: "Distance & Wind Speed") {
                                bootstrapButtonGroup(
                                    options: DistanceUnit.allCases,
                                    selected: settings.distanceUnit,
                                    label: { $0.title }
                                ) { unit in
                                    settings.distanceUnit = unit
                                }
                            }
                        }
                        .padding(14)
                    }

                    // Route & Stops Card
                    BSCard(headerTitle: "Route & Stop Discovery", headerIcon: "fuelpump.fill") {
                        VStack(alignment: .leading, spacing: 14) {
                            settingGroup(title: "Weather Checkpoint Spacing") {
                                bootstrapButtonGroup(
                                    options: checkpointIntervals,
                                    selected: settings.checkpointIntervalMinutes,
                                    label: { "\($0) min" }
                                ) { minutes in
                                    settings.checkpointIntervalMinutes = minutes
                                }
                            }

                            Divider().overlay(BSColor.border)

                            settingGroup(title: "Max Stop Detour Radius") {
                                bootstrapButtonGroup(
                                    options: detourOptions,
                                    selected: settings.maxDetourMiles,
                                    label: { settings.formatDistance($0 * 1609.344) }
                                ) { miles in
                                    settings.maxDetourMiles = miles
                                    viewModel.refreshStops(settings: settings)
                                }
                            }

                            Text("Controls how frequently weather checkpoints are sampled along your route and how far off the highway gas stations, restaurants, and hotels are searched.")
                                .font(.caption)
                                .foregroundStyle(BSColor.mutedText)
                        }
                        .padding(14)
                    }

                    // Turn-by-Turn Handoff Card
                    BSCard(headerTitle: "Turn-by-Turn Navigation", headerIcon: "arrow.triangle.turn.up.right.diamond.fill") {
                        VStack(alignment: .leading, spacing: 10) {
                            settingGroup(title: "Default Maps App") {
                                bootstrapButtonGroup(
                                    options: PreferredMapsApp.allCases,
                                    selected: settings.preferredMapsApp,
                                    label: { $0.title }
                                ) { app in
                                    settings.preferredMapsApp = app
                                }
                            }
                        }
                        .padding(14)
                    }

                    // Attribution Card
                    BSCard(headerTitle: "Data Sources & Attribution", headerIcon: "info.circle.fill") {
                        VStack(spacing: 0) {
                            infoRow(label: "Maps, Routing & Stops", value: "Apple MapKit")
                            Divider().overlay(BSColor.border)
                            infoRow(label: "Weather Forecasts", value: "Apple Weather")
                            AppleWeatherAttributionView()
                                .padding(.horizontal, 14)
                                .padding(.bottom, 11)
                            Divider().overlay(BSColor.border)
                            infoRow(label: "US Severe Alerts", value: "National Weather Service")
                            Divider().overlay(BSColor.border)
                            infoRow(label: "UI Style", value: "Bootstrap 5")
                        }
                    }
                }
                .padding(16)
            }
            .background(BSColor.tertiaryBackground)
        }
    }

    private func settingGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(BSColor.mutedText)
            content()
        }
    }

    private func bootstrapButtonGroup<T: Hashable>(
        options: [T],
        selected: T,
        label: @escaping (T) -> String,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element) { index, option in
                let isSelected = option == selected

                Button {
                    onSelect(option)
                } label: {
                    Text(label(option))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : BSColor.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 6)
                        .background(isSelected ? BSColor.primary : BSColor.bodyBackground)
                }
                .buttonStyle(.plain)

                if index < options.count - 1 {
                    Rectangle()
                        .fill(BSColor.primary.opacity(0.6))
                        .frame(width: 1)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BSRadius.md, style: .continuous)
                .stroke(BSColor.primary, lineWidth: 1)
        )
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(BSColor.bodyText)
            Spacer()
            BSBadge(text: value, variant: .light, pill: false)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
