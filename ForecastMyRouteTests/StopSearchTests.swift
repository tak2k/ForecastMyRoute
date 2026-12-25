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

    func testZoomingInAddsStopsWithoutRepeatingSearches() async throws {
        let service = AreaStopSearch()
        let viewModel = RoutePlannerViewModel(poiService: service)
        let settings = AppSettings()
        viewModel.routePlan = makePlan()
        viewModel.toggleStopCategory(.gasStation, settings: settings)
        try await waitForStops(viewModel)
        XCTAssertEqual(viewModel.stopsByCategory[.gasStation]?.map(\.name), ["First"])

        let area = MapArea(center: Coordinate(latitude: 38, longitude: -122), latitudeDelta: 0.4, longitudeDelta: 0.4)
        viewModel.mapMoved(to: area, settings: settings)
        try await waitForStops(viewModel)
        XCTAssertEqual(viewModel.stopsByCategory[.gasStation]?.map(\.name), ["First", "Zoomed"])

        // The same spot again, the whole country, and a place far from the route: none need a search.
        viewModel.mapMoved(to: area, settings: settings)
        XCTAssertFalse(viewModel.isLoadingStops)
        viewModel.mapMoved(to: MapArea(center: area.center, latitudeDelta: 30, longitudeDelta: 30), settings: settings)
        XCTAssertFalse(viewModel.isLoadingStops)
        viewModel.mapMoved(
            to: MapArea(center: Coordinate(latitude: 45, longitude: -100), latitudeDelta: 0.4, longitudeDelta: 0.4),
            settings: settings
        )
        XCTAssertFalse(viewModel.isLoadingStops)

        // Zooming in further does, because each search returns a limited number of places.
        viewModel.mapMoved(to: MapArea(center: area.center, latitudeDelta: 0.1, longitudeDelta: 0.1), settings: settings)
        XCTAssertTrue(viewModel.isLoadingStops)
        try await waitForStops(viewModel)
        let searches = await service.areaSearches
        XCTAssertEqual(searches, 2)
    }

    func testSearchesOnceNearEachFillUpPoint() async {
        let service = AreaStopSearch()
        let viewModel = RoutePlannerViewModel(poiService: service)
        let settings = AppSettings()
        viewModel.routePlan = makePlan()

        // The stub's station is 10 km along, which is in reach of a fill-up at 50 km.
        await viewModel.findGasStation(before: 50_000, settings: settings)
        XCTAssertEqual(viewModel.stopsByCategory[.gasStation]?.map(\.name), ["Zoomed"])
        XCTAssertTrue(viewModel.hasSearchedForFuel(at: 50_000))
        await viewModel.findGasStation(before: 50_000, settings: settings)
        var searches = await service.areaSearches
        XCTAssertEqual(searches, 1)

        // Out of reach of a fill-up at 85 km, so it looks further back once and then gives up.
        await viewModel.findGasStation(before: 85_000, settings: settings)
        XCTAssertTrue(viewModel.hasSearchedForFuel(at: 85_000))
        searches = await service.areaSearches
        XCTAssertEqual(searches, 3)
    }

    private func waitForStops(_ viewModel: RoutePlannerViewModel) async throws {
        for _ in 0..<100 where viewModel.isLoadingStops {
            try await Task.sleep(for: .milliseconds(50))
        }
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

private actor AreaStopSearch: StopSearching {
    private(set) var areaSearches = 0

    func searchStops(for plan: RoutePlan, categories: Set<StopCategory>, maxDetourMeters: Double) async -> [RouteStop] {
        [stop("First", along: 0, at: plan.origin.coordinate)]
    }

    func searchStops(
        in area: MapArea,
        for plan: RoutePlan,
        category: StopCategory,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        areaSearches += 1
        return [stop("Zoomed", along: 10_000, at: Coordinate(latitude: 38, longitude: -121.9))]
    }

    private func stop(_ name: String, along: Double, at coordinate: Coordinate) -> RouteStop {
        RouteStop(
            id: name,
            name: name,
            category: .gasStation,
            coordinate: coordinate,
            address: "",
            phoneNumber: nil,
            websiteURL: nil,
            distanceFromRouteMeters: 0,
            distanceAlongRouteMeters: along,
            estimatedArrival: Date(),
            nearestForecast: nil
        )
    }
}

private struct SlowStopSearch: StopSearching {
    func searchStops(
        in area: MapArea,
        for plan: RoutePlan,
        category: StopCategory,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        []
    }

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
