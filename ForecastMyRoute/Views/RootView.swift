import SwiftUI

enum AppTab: Hashable {
    case weather
    case plan
    case trips
    case settings
}

struct RootView: View {
    @State private var selectedTab: AppTab = .weather
    @Environment(RoutePlannerViewModel.self) private var plannerViewModel
    @Environment(LocationService.self) private var locationService
    @Environment(PlusStore.self) private var plus
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var bindablePlus = plus

        TabView(selection: $selectedTab) {
            HomeView(onPlanDrive: { destination in
                plannerViewModel.suggestedDestination = destination
                selectedTab = .plan
                plannerViewModel.showSearchSheet = true
            })
            .tabItem {
                Label("Weather", systemImage: "cloud.sun.fill")
            }
            .tag(AppTab.weather)

            RoutePlannerView()
                .tabItem {
                    Label("Route", systemImage: "map.fill")
                }
                .tag(AppTab.plan)

            SavedTripsView(onSelectTrip: {
                selectedTab = .plan
            })
            .tabItem {
                Label("Trips", systemImage: "bookmark.fill")
            }
            .tag(AppTab.trips)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(AppTab.settings)
        }
        .tint(BSColor.primary)
        .sheet(item: $bindablePlus.requestedFeature) { PaywallView(feature: $0) }
        .task { await plus.start() }
        .onChange(of: scenePhase) { _, phase in
            // A subscription can start or end outside the app.
            if phase == .active {
                Task { await plus.refresh() }
            }
        }
        .onAppear {
            locationService.requestLocation()
        }
    }
}
