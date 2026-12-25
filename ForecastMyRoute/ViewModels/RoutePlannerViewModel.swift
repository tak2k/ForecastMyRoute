import Foundation
import MapKit
import Observation
import SwiftUI

enum PlannerSheetTab: String, CaseIterable, Identifiable {
    case timeline
    case stops
    case optimizer
    case fuel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .timeline: return "Weather"
        case .stops: return "Stops"
        case .optimizer: return "Best Time"
        case .fuel: return "Fuel"
        }
    }

    var icon: String {
        switch self {
        case .timeline: return "cloud.sun.fill"
        case .stops: return "fuelpump.fill"
        case .optimizer: return "clock.badge.checkmark"
        case .fuel: return "dollarsign.circle.fill"
        }
    }
}

enum MapVisualStyle: String, CaseIterable, Identifiable {
    case standard
    case hybrid
    case imagery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "Standard"
        case .hybrid: return "Hybrid"
        case .imagery: return "Satellite"
        }
    }

    var mapStyle: MapStyle {
        switch self {
        case .standard: return .standard(elevation: .realistic)
        case .hybrid: return .hybrid(elevation: .realistic)
        case .imagery: return .imagery(elevation: .realistic)
        }
    }
}

struct SampleRoutePreset: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let origin: RouteLocation
    let destination: RouteLocation

    static let presets: [SampleRoutePreset] = [
        SampleRoutePreset(
            title: "San Francisco → Lake Tahoe",
            subtitle: "Coastal fog to Sierra mountain weather",
            origin: RouteLocation(
                name: "San Francisco, CA",
                subtitle: "California, United States",
                coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194)
            ),
            destination: RouteLocation(
                name: "South Lake Tahoe, CA",
                subtitle: "California, United States",
                coordinate: Coordinate(latitude: 38.9399, longitude: -119.9772)
            )
        ),
        SampleRoutePreset(
            title: "Denver → Aspen",
            subtitle: "I-70 mountain pass forecast",
            origin: RouteLocation(
                name: "Denver, CO",
                subtitle: "Colorado, United States",
                coordinate: Coordinate(latitude: 39.7392, longitude: -104.9903)
            ),
            destination: RouteLocation(
                name: "Aspen, CO",
                subtitle: "Colorado, United States",
                coordinate: Coordinate(latitude: 39.1911, longitude: -106.8175)
            )
        ),
        SampleRoutePreset(
            title: "Seattle → Portland",
            subtitle: "I-5 Pacific Northwest corridor",
            origin: RouteLocation(
                name: "Seattle, WA",
                subtitle: "Washington, United States",
                coordinate: Coordinate(latitude: 47.6062, longitude: -122.3321)
            ),
            destination: RouteLocation(
                name: "Portland, OR",
                subtitle: "Oregon, United States",
                coordinate: Coordinate(latitude: 45.5152, longitude: -122.6784)
            )
        )
    ]
}

@MainActor
@Observable
final class RoutePlannerViewModel {
    private let routeService: RouteService
    private let weatherService: any WeatherProviding
    private let poiService: any StopSearching
    private let plus: PlusStore

    var origin: RouteLocation?
    var destination: RouteLocation?
    var departureDate: Date = Date()
    /// Filled in by the Weather tab. Kept apart from `destination` so canceling leaves the current route alone.
    var suggestedDestination: RouteLocation?

    var routePlan: RoutePlan?
    var stopsByCategory: [StopCategory: [RouteStop]] = [:]
    var enabledStopCategories: Set<StopCategory> = []

    var selectedForecast: WaypointForecast?
    var selectedStop: RouteStop?
    var showAlertsSheet: Bool = false
    var showSearchSheet: Bool = false
    var selectedSheetTab: PlannerSheetTab = .timeline
    var mapVisualStyle: MapVisualStyle = .standard

    var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 39.8283, longitude: -98.5795),
            span: MKCoordinateSpan(latitudeDelta: 26, longitudeDelta: 34)
        )
    )

    var isLoadingRoute: Bool = false
    var loadingStatusText: String = ""
    var isLoadingStops: Bool { !stopsTasks.isEmpty || areaTask != nil }
    var errorMessage: String?

    private var routeTask: Task<Void, Never>?
    /// The stops of the drive being calculated, until it's ready.
    private var pendingStops: [PlannedStop]?
    /// One search per category, so starting one never cancels another.
    private var stopsTasks: [StopCategory: Task<Void, Never>] = [:]

    /// About 100 miles top to bottom. Further out, one search can't fill the screen usefully.
    private static let widestAreaSearch = 1.5
    private var areaTask: Task<Void, Never>?
    private var visibleArea: MapArea?
    private var searchedAreas: [StopCategory: [MapArea]] = [:]
    /// Fill-up points already searched, in miles from the start.
    private var searchedFuelPoints: Set<Int> = []

    init(
        routeService: RouteService = RouteService(),
        weatherService: any WeatherProviding = WeatherKitService(),
        poiService: any StopSearching = RoutePOIService(),
        plus: PlusStore? = nil
    ) {
        self.plus = plus ?? PlusStore()
        self.routeService = routeService
        self.weatherService = weatherService
        self.poiService = poiService
    }

    var visibleStops: [RouteStop] {
        StopCategory.allCases
            .filter { enabledStopCategories.contains($0) }
            .flatMap { stopsByCategory[$0] ?? [] }
            .sorted { $0.distanceAlongRouteMeters < $1.distanceAlongRouteMeters }
    }

    // MARK: - Added stops

    func plannedStop(_ stop: RouteStop) -> PlannedStop? {
        routePlan?.stops.first { $0.id == stop.id }
    }

    var canAddStop: Bool {
        currentStops.count < PlannedStop.maximumPerDrive
    }

    func addStop(_ stop: RouteStop, settings: AppSettings) {
        guard canAddStop, !currentStops.contains(where: { $0.id == stop.id }) else { return }
        replan(
            with: (currentStops + [PlannedStop(stop)]).sorted { $0.distanceAlongRouteMeters < $1.distanceAlongRouteMeters },
            settings: settings
        )
    }

    func removeStop(id: String, settings: AppSettings) {
        replan(with: currentStops.filter { $0.id != id }, settings: settings)
    }

    func setPause(_ minutes: Int, forStop id: String, settings: AppSettings) {
        replan(
            with: currentStops.map { stop in
                var stop = stop
                if stop.id == id { stop.pauseMinutes = minutes }
                return stop
            },
            settings: settings
        )
    }

    /// Includes changes still being calculated, so a quick second change doesn't undo the first.
    private var currentStops: [PlannedStop] {
        pendingStops ?? routePlan?.stops ?? []
    }

    private func replan(with stops: [PlannedStop], settings: AppSettings) {
        guard let plan = routePlan else { return }
        origin = plan.origin
        destination = plan.destination
        departureDate = plan.departureDate
        startPlanning(stops: stops, settings: settings)
    }

    // MARK: - Planning

    /// Keeps the added stops when the drive still starts and ends in the same places.
    func planRoute(settings: AppSettings) {
        let isSameDrive = routePlan?.origin.coordinate.weatherKey == origin?.coordinate.weatherKey
            && routePlan?.destination.coordinate.weatherKey == destination?.coordinate.weatherKey
        startPlanning(stops: isSameDrive ? currentStops : [], settings: settings)
    }

    private func startPlanning(stops: [PlannedStop], settings: AppSettings) {
        guard let origin, let destination else {
            errorMessage = "Choose both a starting point and a destination to map your route."
            return
        }

        // Sample routes don't use up the free monthly allowance.
        let isSample = SampleRoutePreset.presets.contains { $0.origin == origin && $0.destination == destination }

        routeTask?.cancel()
        cancelStopSearches()
        pendingStops = stops
        errorMessage = nil
        isLoadingRoute = true
        loadingStatusText = "Calculating driving route..."
        selectedForecast = nil
        selectedStop = nil
        stopsByCategory = [:]

        let activeDeparture = departureDate
        let intervalMinutes = settings.checkpointIntervalMinutes
        let detourMeters = settings.maxDetourMeters

        routeTask = Task {
            do {
                let calculated = try await routeService.calculateDrivingRoute(
                    from: origin,
                    to: destination,
                    stops: stops,
                    departureDate: activeDeparture
                )
                try Task.checkCancellation()
                let placedStops = zip(stops, calculated.stopDistancesMeters).map { stop, meters in
                    var stop = stop
                    stop.distanceAlongRouteMeters = meters
                    return stop
                }
                let pauseSeconds = placedStops.reduce(0) { $0 + TimeInterval($1.pauseMinutes) * 60 }

                loadingStatusText = "Sampling weather checkpoints..."
                let sampledWaypoints = placedStops.delaying(RouteSamplingEngine.sampleWaypoints(
                    coordinates: calculated.polylineCoordinates,
                    totalDistanceMeters: calculated.distanceMeters,
                    expectedTravelTimeSeconds: calculated.expectedTravelTimeSeconds,
                    departureDate: activeDeparture,
                    intervalMinutes: intervalMinutes,
                    maxWaypoints: 12,
                    originName: origin.displayTitle,
                    destinationName: destination.displayTitle
                ))

                loadingStatusText = "Fetching en-route weather & alerts..."
                async let weatherResultTask = weatherService.fetchRouteWeather(
                    waypoints: sampledWaypoints,
                    departureDate: activeDeparture,
                    totalDuration: calculated.expectedTravelTimeSeconds + pauseSeconds
                )
                async let namedWaypointsTask = routeService.enrichLocalityNames(for: sampledWaypoints)

                let weatherResult = try await weatherResultTask
                let namedWaypoints = await namedWaypointsTask
                try Task.checkCancellation()

                let namedForecasts = zip(weatherResult.forecasts, namedWaypoints).map { forecast, namedWaypoint in
                    WaypointForecast(
                        waypoint: RouteWaypoint(
                            id: forecast.waypoint.id,
                            index: namedWaypoint.index,
                            coordinate: namedWaypoint.coordinate,
                            distanceFromStartMeters: namedWaypoint.distanceFromStartMeters,
                            expectedTravelTimeSeconds: namedWaypoint.expectedTravelTimeSeconds,
                            eta: forecast.waypoint.eta,
                            localityName: namedWaypoint.localityName,
                            stateCode: namedWaypoint.stateCode,
                            isOrigin: namedWaypoint.isOrigin,
                            isDestination: namedWaypoint.isDestination
                        ),
                        temperatureCelsius: forecast.temperatureCelsius,
                        apparentTemperatureCelsius: forecast.apparentTemperatureCelsius,
                        precipitationProbability: forecast.precipitationProbability,
                        precipitationMM: forecast.precipitationMM,
                        windSpeedKmh: forecast.windSpeedKmh,
                        windGustsKmh: forecast.windGustsKmh,
                        visibilityMeters: forecast.visibilityMeters,
                        condition: forecast.condition,
                        isDay: forecast.isDay,
                        alerts: forecast.alerts
                    )
                }

                let segments = RouteSamplingEngine.buildColoredSegments(
                    polyline: calculated.polylineCoordinates,
                    forecasts: namedForecasts
                )

                let plan = RoutePlan(
                    origin: origin,
                    destination: destination,
                    departureDate: activeDeparture,
                    totalDistanceMeters: calculated.distanceMeters,
                    expectedTravelTimeSeconds: calculated.expectedTravelTimeSeconds,
                    polylineCoordinates: calculated.polylineCoordinates,
                    segments: segments,
                    forecasts: namedForecasts,
                    alerts: weatherResult.alerts,
                    alertCheckFailed: weatherResult.alertCheckFailed,
                    departureComparisons: weatherResult.departureComparisons,
                    stops: placedStops
                )

                // Drop anything found for the previous route while this one was loading.
                self.cancelStopSearches()
                self.stopsByCategory = [:]
                self.routePlan = plan
                self.pendingStops = nil
                if !isSample {
                    self.plus.recordRoute(from: origin, to: destination)
                }
                self.isLoadingRoute = false
                self.loadingStatusText = ""
                withAnimation(.easeInOut(duration: 0.45)) {
                    self.cameraPosition = .region(plan.boundingRegion)
                }

                self.loadStops(for: self.enabledStopCategories, maxDetourMeters: detourMeters)
            } catch is CancellationError {
                return
            } catch {
                // A replaced request can fail with URLError.cancelled; the newer one owns the UI now.
                if Task.isCancelled { return }
                self.isLoadingRoute = false
                self.loadingStatusText = ""
                self.pendingStops = nil
                self.errorMessage = error.localizedDescription
                // The earlier drive is still showing, so give it back its gas, food and hotels.
                self.loadStops(for: self.enabledStopCategories, maxDetourMeters: detourMeters)
            }
        }
    }

    func loadPreset(_ preset: SampleRoutePreset, settings: AppSettings) {
        origin = preset.origin
        destination = preset.destination
        departureDate = Date()
        enabledStopCategories = [.gasStation]
        planRoute(settings: settings)
    }

    func loadSavedTrip(_ trip: SavedTrip, settings: AppSettings) {
        if let feature = plus.blockedFeature(from: trip.originLocation, to: trip.destinationLocation, departure: Date()) {
            plus.requestedFeature = feature
            return
        }
        origin = trip.originLocation
        destination = trip.destinationLocation
        departureDate = Date()
        startPlanning(stops: trip.stops, settings: settings)
    }

    func applyDepartureDate(_ newDate: Date, settings: AppSettings) {
        departureDate = newDate
        planRoute(settings: settings)
    }

    /// Finds gas stations for the Fuel tab without switching on their map pins.
    func loadGasStationsIfNeeded(settings: AppSettings) {
        if stopsByCategory[.gasStation] == nil && stopsTasks[.gasStation] == nil {
            loadStops(for: [.gasStation], maxDetourMeters: settings.maxDetourMeters)
        }
    }

    var isLoadingGasStations: Bool { stopsTasks[.gasStation] != nil }

    func hasSearchedForFuel(at meters: Double) -> Bool {
        searchedFuelPoints.contains(Self.fuelPointKey(meters))
    }

    /// Looks for gas stations just before the point where the tank runs low, because the search along
    /// the whole route only checks a few places and can miss it.
    func findGasStation(before meters: Double, settings: AppSettings) async {
        guard let plan = routePlan, plan.totalDistanceMeters > 0, !hasSearchedForFuel(at: meters) else { return }
        let cumulative = RouteSamplingEngine.cumulativeDistances(along: plan.polylineCoordinates)
        let polylineLength = cumulative.last ?? 0

        // The last stretch first, then further back.
        for milesBack in [10.0, 30.0] {
            let distance = max(0, meters - milesBack * 1609.344)
            let center = RouteSamplingEngine.interpolateCoordinate(
                atDistance: polylineLength * distance / plan.totalDistanceMeters,
                coordinates: plan.polylineCoordinates,
                cumulativeDistances: cumulative
            )
            let found = await poiService.searchStops(
                in: MapArea(center: center, latitudeDelta: 0.3, longitudeDelta: 0.35),
                for: plan,
                category: .gasStation,
                maxDetourMeters: settings.maxDetourMeters
            )
            // A replaced route has fill-ups of its own.
            guard !Task.isCancelled, routePlan?.id == plan.id else { return }
            let reachable = (meters - FuelPlanner.stationSearchMeters)...meters
            if found.contains(where: { reachable.contains($0.distanceAlongRouteMeters) }) {
                searchedFuelPoints.insert(Self.fuelPointKey(meters))
                stopsByCategory[.gasStation] = RoutePOIService.merge(found, into: stopsByCategory[.gasStation] ?? [])
                return
            }
        }
        searchedFuelPoints.insert(Self.fuelPointKey(meters))
    }

    private static func fuelPointKey(_ meters: Double) -> Int {
        Int((meters / 1609.344).rounded())
    }

    func toggleStopCategory(_ category: StopCategory, settings: AppSettings) {
        if enabledStopCategories.contains(category) {
            enabledStopCategories.remove(category)
            if selectedStop?.category == category {
                selectedStop = nil
            }
        } else {
            enabledStopCategories.insert(category)
            if stopsByCategory[category] == nil && stopsTasks[category] == nil {
                loadStops(for: [category], maxDetourMeters: settings.maxDetourMeters)
            }
            searchVisibleArea(settings: settings)
        }
    }

    func ensureAllStopsLoaded(settings: AppSettings) {
        if enabledStopCategories.isEmpty {
            enabledStopCategories = Set(StopCategory.allCases)
        }
        let missing = enabledStopCategories.filter { stopsByCategory[$0] == nil && stopsTasks[$0] == nil }
        if !missing.isEmpty {
            loadStops(for: missing, maxDetourMeters: settings.maxDetourMeters)
        }
    }

    func refreshStops(settings: AppSettings) {
        cancelStopSearches()
        stopsByCategory = [:]
        guard !enabledStopCategories.isEmpty else { return }
        loadStops(for: enabledStopCategories, maxDetourMeters: settings.maxDetourMeters)
    }

    private func loadStops(for categories: Set<StopCategory>, maxDetourMeters: Double) {
        guard let plan = routePlan else { return }

        for category in categories {
            stopsTasks[category]?.cancel()
            stopsTasks[category] = Task {
                let results = await poiService.searchStops(
                    for: plan,
                    categories: [category],
                    maxDetourMeters: maxDetourMeters
                )
                if Task.isCancelled { return }

                stopsByCategory[category] = RoutePOIService.merge(results, into: stopsByCategory[category] ?? [])
                stopsTasks[category] = nil
            }
        }
    }

    private func cancelStopSearches() {
        stopsTasks.values.forEach { $0.cancel() }
        stopsTasks = [:]
        areaTask?.cancel()
        areaTask = nil
        searchedAreas = [:]
        searchedFuelPoints = []
    }

    /// Call when the map stops moving, to look for more stops in the part now showing.
    func mapMoved(to area: MapArea, settings: AppSettings) {
        visibleArea = area
        searchVisibleArea(settings: settings)
    }

    private func searchVisibleArea(settings: AppSettings) {
        // Whatever was being searched is no longer what's on screen.
        areaTask?.cancel()
        areaTask = nil

        guard let plan = routePlan, let area = visibleArea, area.latitudeDelta <= Self.widestAreaSearch else { return }
        let categories = StopCategory.allCases.filter { category in
            enabledStopCategories.contains(category)
                && !(searchedAreas[category] ?? []).contains { $0.covers(area) }
        }
        let detourMeters = settings.maxDetourMeters
        guard !categories.isEmpty else { return }
        let distanceToRoute = RouteSamplingEngine.projectPoint(area.center, onto: plan.polylineCoordinates)
            .distanceFromRouteMeters
        guard distanceToRoute <= area.radiusMeters + detourMeters else { return }

        areaTask = Task {
            // Wait for the map to settle, because Apple limits how often apps can search.
            try? await Task.sleep(for: .milliseconds(500))
            for category in categories {
                if Task.isCancelled { return }
                let results = await poiService.searchStops(
                    in: area,
                    for: plan,
                    category: category,
                    maxDetourMeters: detourMeters
                )
                if Task.isCancelled { return }
                stopsByCategory[category] = RoutePOIService.merge(results, into: stopsByCategory[category] ?? [])
                // An empty answer can also mean the search failed, so allow another try.
                if !results.isEmpty {
                    searchedAreas[category, default: []].append(area)
                }
            }
            areaTask = nil
        }
    }

    func focusOn(coordinate: Coordinate, spanDelta: Double = 0.22) {
        withAnimation(.easeInOut(duration: 0.35)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: coordinate.clCoordinate,
                    span: MKCoordinateSpan(latitudeDelta: spanDelta, longitudeDelta: spanDelta)
                )
            )
        }
    }

    func recenterOnRoute() {
        guard let plan = routePlan else { return }
        withAnimation(.easeInOut(duration: 0.4)) {
            cameraPosition = .region(plan.boundingRegion)
        }
    }

    func swapEndpoints() {
        let temp = origin
        origin = destination
        destination = temp
    }

    func clearRoute() {
        routeTask?.cancel()
        cancelStopSearches()
        routePlan = nil
        pendingStops = nil
        stopsByCategory = [:]
        selectedForecast = nil
        selectedStop = nil
        errorMessage = nil
    }
}
