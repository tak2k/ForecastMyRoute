import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(RoutePlannerViewModel.self) private var viewModel
    @Environment(PlusStore.self) private var plus
    @State private var showManageSubscription = false

    private let detourOptions: [Double] = [1.0, 3.0, 5.0, 10.0]
    private let checkpointIntervals: [Int] = [30, 45, 60]

    var body: some View {
        @Bindable var bindableSettings = settings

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
                    plusCard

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

                    BSCard(headerTitle: "Your Vehicle", headerIcon: "car.fill") {
                        VStack(alignment: .leading, spacing: 14) {
                            NumberField(title: "Miles per gallon", value: $bindableSettings.milesPerGallon, range: 1...150)
                            NumberField(title: "Tank size (gallons)", value: $bindableSettings.tankGallons, range: 1...200)
                            Picker("Fuel", selection: $bindableSettings.fuelGrade) {
                                ForEach(FuelGrade.allCases) { Text($0.title).tag($0) }
                            }
                            Text("Used to estimate fuel cost and fill-ups on your drives.")
                                .font(.caption)
                                .foregroundStyle(BSColor.mutedText)
                        }
                        .font(.subheadline)
                        .foregroundStyle(BSColor.bodyText)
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
                            infoRow(label: "Average Gas Prices", value: "US EIA")
                            Divider().overlay(BSColor.border)
                            infoRow(label: "Radar", value: "NWS via Iowa State")
                            Divider().overlay(BSColor.border)
                            infoRow(label: "US Air Quality", value: "EPA AirNow")
                            Divider().overlay(BSColor.border)
                            infoRow(label: "UI Style", value: "Bootstrap 5")
                        }
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(BSColor.tertiaryBackground)
        }
        .manageSubscriptionsSheet(isPresented: $showManageSubscription)
    }

    private var plusCard: some View {
        BSCard(headerTitle: "SkylineForecast Plus", headerIcon: "star.fill") {
            VStack(alignment: .leading, spacing: 12) {
                Text(plus.isPlus
                    ? "You have Plus. Thank you!"
                    : "Unlimited route forecasts, Best Time to Leave, trip fuel cost and more.")
                    .font(.subheadline)
                    .foregroundStyle(BSColor.bodyText)
                Button(plus.isPlus ? "Manage Subscription" : "See Plus") {
                    if plus.isPlus {
                        showManageSubscription = true
                    } else {
                        plus.requestedFeature = .overview
                    }
                }
                .buttonStyle(BSButtonStyle(variant: .primary, outlined: plus.isPlus, size: .md, fullWidth: true))
            }
            .padding(14)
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
