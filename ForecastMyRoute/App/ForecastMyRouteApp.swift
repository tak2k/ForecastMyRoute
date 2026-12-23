import SwiftData
import SwiftUI

@main
struct ForecastMyRouteApp: App {
    @State private var settings = AppSettings()
    @State private var locationService = LocationService()
    @State private var placesStore = PlacesStore()
    @State private var plannerViewModel = RoutePlannerViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(locationService)
                .environment(placesStore)
                .environment(plannerViewModel)
        }
        .modelContainer(for: SavedTrip.self)
    }
}
