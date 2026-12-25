import CoreLocation
import Foundation
import MapKit

enum RouteServiceError: LocalizedError {
    case noRouteFound
    case emptyPolyline

    var errorDescription: String? {
        switch self {
        case .noRouteFound:
            return "No driving route could be found between these two locations."
        case .emptyPolyline:
            return "The calculated route did not contain valid map geometry."
        }
    }
}

struct CalculatedRoute: Sendable {
    let distanceMeters: Double
    let expectedTravelTimeSeconds: TimeInterval
    let polylineCoordinates: [Coordinate]
    /// How far into the drive each added stop is.
    var stopDistancesMeters: [Double] = []

    /// Puts the parts between stops together into one drive.
    static func joining(_ legs: [CalculatedRoute]) -> CalculatedRoute {
        var coordinates: [Coordinate] = []
        var distances: [Double] = []
        var total = 0.0
        for leg in legs {
            // Each part starts where the one before it ended.
            coordinates += leg.polylineCoordinates.first == coordinates.last && !coordinates.isEmpty
                ? Array(leg.polylineCoordinates.dropFirst())
                : leg.polylineCoordinates
            total += leg.distanceMeters
            distances.append(total)
        }
        return CalculatedRoute(
            distanceMeters: total,
            expectedTravelTimeSeconds: legs.reduce(0) { $0 + $1.expectedTravelTimeSeconds },
            polylineCoordinates: coordinates,
            stopDistancesMeters: Array(distances.dropLast())
        )
    }
}

struct RouteService: Sendable {
    func calculateDrivingRoute(
        from origin: RouteLocation,
        to destination: RouteLocation,
        stops: [PlannedStop] = [],
        departureDate: Date
    ) async throws -> CalculatedRoute {
        let points = [origin.coordinate] + stops.map(\.coordinate) + [destination.coordinate]
        var legs: [CalculatedRoute] = []
        var departure = departureDate
        for index in 1..<points.count {
            try Task.checkCancellation()
            let leg = try await calculateLeg(from: points[index - 1], to: points[index], departureDate: departure)
            legs.append(leg)
            let pause = index <= stops.count ? TimeInterval(stops[index - 1].pauseMinutes) * 60 : 0
            departure += leg.expectedTravelTimeSeconds + pause
        }
        return CalculatedRoute.joining(legs)
    }

    private func calculateLeg(
        from origin: Coordinate,
        to destination: Coordinate,
        departureDate: Date
    ) async throws -> CalculatedRoute {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.clCoordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.clCoordinate))
        request.transportType = .automobile
        request.departureDate = departureDate
        request.requestsAlternateRoutes = false

        let directions = MKDirections(request: request)
        let response = try await directions.calculate()
        guard let route = response.routes.first else {
            throw RouteServiceError.noRouteFound
        }

        let pointCount = route.polyline.pointCount
        guard pointCount > 0 else {
            throw RouteServiceError.emptyPolyline
        }

        var rawCoords = Array(repeating: CLLocationCoordinate2D(), count: pointCount)
        route.polyline.getCoordinates(&rawCoords, range: NSRange(location: 0, length: pointCount))
        let coordinates = rawCoords.map { Coordinate($0) }

        return CalculatedRoute(
            distanceMeters: route.distance,
            expectedTravelTimeSeconds: route.expectedTravelTime,
            polylineCoordinates: coordinates
        )
    }

    func enrichLocalityNames(for waypoints: [RouteWaypoint]) async -> [RouteWaypoint] {
        var updated = waypoints
        let geocoder = CLGeocoder()

        for idx in updated.indices {
            if Task.isCancelled { break }
            // Endpoints keep the name the user picked, but still need their state for gas prices.
            let keepsName = updated[idx].isOrigin || updated[idx].isDestination
            let location = updated[idx].coordinate.clLocation
            if let placemark = try? await geocoder.reverseGeocodeLocation(location).first {
                let name = Self.formatLocality(from: placemark)
                if !keepsName && !name.isEmpty {
                    updated[idx].localityName = name
                }
                if placemark.isoCountryCode == "US" {
                    updated[idx].stateCode = placemark.administrativeArea
                }
            }
            // Small pause to respect Apple's CLGeocoder rate limits.
            try? await Task.sleep(for: .milliseconds(120))
        }

        return updated
    }

    static func formatLocality(from placemark: CLPlacemark) -> String {
        let city = placemark.locality ?? placemark.subAdministrativeArea ?? placemark.name
        let state = placemark.administrativeArea
        switch (city, state) {
        case let (c?, s?) where !c.isEmpty && !s.isEmpty && c != s:
            return "\(c), \(s)"
        case let (c?, _) where !c.isEmpty:
            return c
        case let (_, s?) where !s.isEmpty:
            return s
        default:
            return ""
        }
    }
}
