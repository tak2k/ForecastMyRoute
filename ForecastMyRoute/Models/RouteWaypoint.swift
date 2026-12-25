import CoreLocation
import Foundation

struct Coordinate: Codable, Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
    }

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var clLocation: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}

struct RouteWaypoint: Identifiable, Hashable, Sendable {
    let id: UUID
    let index: Int
    let coordinate: Coordinate
    let distanceFromStartMeters: Double
    let expectedTravelTimeSeconds: TimeInterval
    var eta: Date
    var localityName: String
    /// Two-letter US state, or nil outside the US or when it couldn't be looked up.
    var stateCode: String?
    let isOrigin: Bool
    let isDestination: Bool

    init(
        id: UUID = UUID(),
        index: Int,
        coordinate: Coordinate,
        distanceFromStartMeters: Double,
        expectedTravelTimeSeconds: TimeInterval,
        eta: Date,
        localityName: String,
        stateCode: String? = nil,
        isOrigin: Bool = false,
        isDestination: Bool = false
    ) {
        self.id = id
        self.index = index
        self.coordinate = coordinate
        self.distanceFromStartMeters = distanceFromStartMeters
        self.expectedTravelTimeSeconds = expectedTravelTimeSeconds
        self.eta = eta
        self.localityName = localityName
        self.stateCode = stateCode
        self.isOrigin = isOrigin
        self.isDestination = isDestination
    }
}
