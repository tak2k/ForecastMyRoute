import SwiftUI

enum AppTab: Hashable {
    case plan
    case trips
    case settings
}

struct RootView: View {
    @State private var selectedTab: AppTab = .plan
    @Environment(LocationService.self) private var locationService

    var body: some View {
        TabView(selection: $selectedTab) {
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
        .onAppear {
            locationService.requestLocation()
        }
    }
}
