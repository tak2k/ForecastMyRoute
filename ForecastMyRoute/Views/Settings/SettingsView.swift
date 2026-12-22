import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(RoutePlannerViewModel.self) private var viewModel

    private let detourOptions: [Double] = [1.0, 3.0, 5.0, 10.0]
    private let checkpointIntervals: [Int] = [30, 45, 60]

    var body: some View {
        @Bindable var bindableSettings = settings

        NavigationStack {
            Form {
                Section("Units") {
                    Picker("Temperature", selection: $bindableSettings.temperatureUnit) {
                        ForEach(TemperatureUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }

                    Picker("Distance & Wind", selection: $bindableSettings.distanceUnit) {
                        ForEach(DistanceUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                }

                Section {
                    Picker("Weather Checkpoint Spacing", selection: $bindableSettings.checkpointIntervalMinutes) {
                        ForEach(checkpointIntervals, id: \.self) { minutes in
                            Text("Every \(minutes) min").tag(minutes)
                        }
                    }

                    Picker("Max Stop Detour", selection: $bindableSettings.maxDetourMiles) {
                        ForEach(detourOptions, id: \.self) { miles in
                            Text(settings.formatDistance(miles * 1609.344)).tag(miles)
                        }
                    }
                    .onChange(of: settings.maxDetourMiles) { _, _ in
                        viewModel.refreshStops(settings: settings)
                    }
                } header: {
                    Text("Route & Stops")
                } footer: {
                    Text("Controls how frequently weather checkpoints are sampled along your route and how far off the highway gas stations, restaurants, and hotels are searched.")
                }

                Section("Turn-by-Turn Handoff") {
                    Picker("Default Maps App", selection: $bindableSettings.preferredMapsApp) {
                        ForEach(PreferredMapsApp.allCases) { app in
                            Text(app.title).tag(app)
                        }
                    }
                }

                Section("Data Sources & Attribution") {
                    LabeledContent("Maps, Routing & Stops", value: "Apple MapKit")
                    LabeledContent("En-Route Weather", value: "Open-Meteo")
                    LabeledContent("US Severe Alerts", value: "National Weather Service")
                    LabeledContent("App Version", value: appVersionString)
                }
            }
            .navigationTitle("Settings")
        }
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
