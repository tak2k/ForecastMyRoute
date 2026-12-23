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
    let routeName: String
}

struct RouteService: Sendable {
    func calculateDrivingRoute(
        from origin: RouteLocation,
        to destination: RouteLocation,
        departureDate: Date
    ) async throws -> CalculatedRoute {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.coordinate.clCoordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.coordinate.clCoordinate))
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
            polylineCoordinates: coordinates,
            routeName: route.name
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
