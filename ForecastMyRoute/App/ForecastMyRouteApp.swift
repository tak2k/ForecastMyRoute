import SwiftData
import SwiftUI

@main
struct ForecastMyRouteApp: App {
    @State private var settings = AppSettings()
    @State private var locationService = LocationService()
    @State private var placesStore = PlacesStore()
    @State private var gasPriceStore = GasPriceStore()
    @State private var plus: PlusStore
    @State private var plannerViewModel: RoutePlannerViewModel

    init() {
        let plus = PlusStore()
        _plus = State(initialValue: plus)
        _plannerViewModel = State(initialValue: RoutePlannerViewModel(plus: plus))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(locationService)
                .environment(placesStore)
                .environment(gasPriceStore)
                .environment(plus)
                .environment(plannerViewModel)
        }
        .modelContainer(for: SavedTrip.self)
    }
}
