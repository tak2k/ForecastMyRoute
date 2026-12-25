import SwiftUI

/// Live radar with the planned drive drawn on it.
struct RouteRadarScreen: View {
    let plan: RoutePlan

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = RadarStore()

    var body: some View {
        if plan.forecasts.contains(where: { RadarSource.covers($0.waypoint.coordinate) }) {
            RadarScreen(
                center: plan.origin.coordinate,
                placeName: "Radar on Your Route",
                store: store,
                route: plan
            )
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                while !Task.isCancelled {
                    await store.load()
                    try? await Task.sleep(for: .seconds(301))
                }
            }
        } else {
            NavigationStack {
                BSAlertBanner(
                    variant: .info,
                    title: "Radar isn't available for this drive",
                    message: "It covers the lower 48 US states."
                )
                .padding(16)
                .frame(maxHeight: .infinity, alignment: .top)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
    }
}
