import Foundation

/// A stop the user added to their drive.
struct PlannedStop: Codable, Hashable, Identifiable, Sendable {
    static let maximumPerDrive = 8
    /// 600 is a night at a hotel.
    static let pauseChoices = [0, 10, 20, 30, 45, 60, 90, 120, 240, 600]

    let id: String
    let name: String
    let category: StopCategory
    let coordinate: Coordinate
    let address: String
    let phoneNumber: String?
    let websiteURL: URL?
    var pauseMinutes: Int
    /// How far into the drive it is, following the current route.
    var distanceAlongRouteMeters: Double

    init(_ stop: RouteStop) {
        id = stop.id
        name = stop.name
        category = stop.category
        coordinate = stop.coordinate
        address = stop.address
        phoneNumber = stop.phoneNumber
        websiteURL = stop.websiteURL
        distanceAlongRouteMeters = stop.distanceAlongRouteMeters
        switch stop.category {
        case .gasStation: pauseMinutes = 10
        case .restaurant: pauseMinutes = 45
        case .hotel: pauseMinutes = 600
        }
    }

    var pauseTitle: String { Self.title(forPause: pauseMinutes) }

    static func title(forPause minutes: Int) -> String {
        switch minutes {
        case 0: return "No wait"
        case ..<60: return "\(minutes) min"
        case 90: return "1½ hr"
        case 600: return "Overnight (10 hr)"
        default: return "\(minutes / 60) hr"
        }
    }
}

extension RoutePlan {
    var totalPauseSeconds: TimeInterval {
        stops.reduce(0) { $0 + TimeInterval($1.pauseMinutes) * 60 }
    }

    /// When the drive gets this far, counting the time spent at earlier stops.
    func arrival(atDistance meters: Double) -> Date {
        let fraction = totalDistanceMeters > 0 ? min(1, max(0, meters / totalDistanceMeters)) : 0
        return departureDate.addingTimeInterval(
            expectedTravelTimeSeconds * fraction + stops.pauseSeconds(before: meters)
        )
    }

    /// The forecast whose time is closest to this one.
    func nearestForecast(to date: Date) -> WaypointForecast? {
        forecasts.min {
            abs($0.waypoint.eta.timeIntervalSince(date)) < abs($1.waypoint.eta.timeIntervalSince(date))
        }
    }

    /// An added stop in the form the stop screens show.
    func routeStop(for stop: PlannedStop) -> RouteStop {
        let arrival = arrival(atDistance: stop.distanceAlongRouteMeters)
        return RouteStop(
            id: stop.id,
            name: stop.name,
            category: stop.category,
            coordinate: stop.coordinate,
            address: stop.address,
            phoneNumber: stop.phoneNumber,
            websiteURL: stop.websiteURL,
            distanceFromRouteMeters: 0,
            distanceAlongRouteMeters: stop.distanceAlongRouteMeters,
            estimatedArrival: arrival,
            nearestForecast: nearestForecast(to: arrival)
        )
    }
}

extension [PlannedStop] {
    /// Time spent at the stops that come before this point.
    func pauseSeconds(before meters: Double) -> TimeInterval {
        filter { $0.distanceAlongRouteMeters < meters - 1 }
            .reduce(0) { $0 + TimeInterval($1.pauseMinutes) * 60 }
    }

    /// Adds the time spent at each stop to the arrival times after it.
    func delaying(_ waypoints: [RouteWaypoint]) -> [RouteWaypoint] {
        waypoints.map { waypoint in
            var delayed = waypoint
            delayed.eta = waypoint.eta.addingTimeInterval(pauseSeconds(before: waypoint.distanceFromStartMeters))
            return delayed
        }
    }

    /// Whether both lists have the same stops with the same waiting times.
    func isSameTrip(as other: [PlannedStop]) -> Bool {
        map(\.id) == other.map(\.id) && map(\.pauseMinutes) == other.map(\.pauseMinutes)
    }
}
