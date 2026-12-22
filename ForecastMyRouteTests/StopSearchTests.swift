import XCTest
@testable import ForecastMyRoute

@MainActor
final class StopSearchTests: XCTestCase {
    func testStartingOneCategoryDoesNotCancelAnother() async throws {
        let viewModel = RoutePlannerViewModel(poiService: SlowStopSearch())
        let settings = AppSettings()
        viewModel.routePlan = makePlan()

        viewModel.toggleStopCategory(.gasStation, settings: settings)
        viewModel.toggleStopCategory(.restaurant, settings: settings)
        XCTAssertTrue(viewModel.isLoadingStops)

        for _ in 0..<100 where viewModel.isLoadingStops {
            try await Task.sleep(for: .milliseconds(50))
        }

        XCTAssertFalse(viewModel.isLoadingStops)
        XCTAssertEqual(viewModel.stopsByCategory[.gasStation]?.count, 1)
        XCTAssertEqual(viewModel.stopsByCategory[.restaurant]?.count, 1)
    }

    func testClearingTheRouteStopsLoading() {
        let viewModel = RoutePlannerViewModel(poiService: SlowStopSearch())
        viewModel.routePlan = makePlan()
        viewModel.toggleStopCategory(.hotel, settings: AppSettings())
        XCTAssertTrue(viewModel.isLoadingStops)

        viewModel.clearRoute()
        XCTAssertFalse(viewModel.isLoadingStops)
    }

    private func makePlan() -> RoutePlan {
        let origin = Coordinate(latitude: 38.0, longitude: -122.0)
        let destination = Coordinate(latitude: 38.0, longitude: -121.0)
        return RoutePlan(
            origin: RouteLocation(name: "Start", subtitle: "", coordinate: origin),
            destination: RouteLocation(name: "End", subtitle: "", coordinate: destination),
            departureDate: Date(),
            totalDistanceMeters: 90_000,
            expectedTravelTimeSeconds: 3600,
            polylineCoordinates: [origin, destination],
            segments: [],
            forecasts: [],
            alerts: [],
            departureComparisons: []
        )
    }
}

private struct SlowStopSearch: StopSearching {
    func searchStops(
        for plan: RoutePlan,
        categories: Set<StopCategory>,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        try? await Task.sleep(for: .milliseconds(100))
        if Task.isCancelled { return [] }
        return categories.map { category in
            RouteStop(
                id: category.rawValue,
                name: category.singularName,
                category: category,
                coordinate: plan.origin.coordinate,
                address: "Near route",
                phoneNumber: nil,
                websiteURL: nil,
                distanceFromRouteMeters: 0,
                distanceAlongRouteMeters: 0,
                estimatedArrival: plan.departureDate,
                nearestForecast: nil
            )
        }
    }
}
