import CoreLocation
import Foundation
import MapKit

protocol StopSearching: Sendable {
    func searchStops(
        for plan: RoutePlan,
        categories: Set<StopCategory>,
        maxDetourMeters: Double
    ) async -> [RouteStop]

    /// Finds stops in one part of the map that are still close enough to the route.
    func searchStops(
        in area: MapArea,
        for plan: RoutePlan,
        category: StopCategory,
        maxDetourMeters: Double
    ) async -> [RouteStop]
}

/// A rectangle of the map.
struct MapArea: Hashable, Sendable {
    let center: Coordinate
    let latitudeDelta: Double
    let longitudeDelta: Double

    var region: MKCoordinateRegion {
        MKCoordinateRegion(
            center: center.clCoordinate,
            span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
        )
    }

    /// From the center to a corner.
    var radiusMeters: Double {
        RouteSamplingEngine.haversineDistanceMeters(
            from: center,
            to: Coordinate(
                latitude: center.latitude + latitudeDelta / 2,
                longitude: center.longitude + longitudeDelta / 2
            )
        )
    }

    /// Whether a search of this area already answers for `other`. Each search returns a limited number of
    /// places, so a much larger area doesn't count.
    func covers(_ other: MapArea) -> Bool {
        latitudeDelta <= other.latitudeDelta * 1.6
            && abs(other.center.latitude - center.latitude) + other.latitudeDelta / 2 <= latitudeDelta / 2 * 1.2
            && abs(other.center.longitude - center.longitude) + other.longitudeDelta / 2 <= longitudeDelta / 2 * 1.2
    }
}

struct RoutePOIService: StopSearching {
    func searchStops(
        for plan: RoutePlan,
        categories: Set<StopCategory>,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        guard !categories.isEmpty, plan.polylineCoordinates.count >= 2 else {
            return []
        }

        let searchCenters = RouteSamplingEngine.sampleSearchCenters(
            along: plan.polylineCoordinates,
            maxCenters: 10
        )
        let searchSpanDelta = max(0.08, min(0.35, (maxDetourMeters * 2.5) / 111_000.0))
        let areas = searchCenters.map {
            MapArea(center: $0, latitudeDelta: searchSpanDelta, longitudeDelta: searchSpanDelta)
        }

        var rawStops: [RouteStop] = []

        for category in StopCategory.allCases where categories.contains(category) {
            if Task.isCancelled { break }
            let categoryStops = await searchCategory(
                category,
                areas: areas,
                plan: plan,
                maxDetourMeters: maxDetourMeters
            )
            rawStops.append(contentsOf: categoryStops)
        }

        return Self.merge(rawStops, into: [])
    }

    func searchStops(
        in area: MapArea,
        for plan: RoutePlan,
        category: StopCategory,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        await searchCategory(category, areas: [area], plan: plan, maxDetourMeters: maxDetourMeters)
    }

    private func searchCategory(
        _ category: StopCategory,
        areas: [MapArea],
        plan: RoutePlan,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        let cumulative = RouteSamplingEngine.cumulativeDistances(along: plan.polylineCoordinates)
        let polylineLength = max(cumulative.last ?? plan.totalDistanceMeters, 1.0)
        var found: [RouteStop] = []

        for area in areas {
            if Task.isCancelled { break }

            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = category.searchTerm
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.poiCategories)
            request.resultTypes = .pointOfInterest
            request.region = area.region

            let search = MKLocalSearch(request: request)
            guard let response = try? await search.start() else {
                continue
            }

            for item in response.mapItems {
                let coord = Coordinate(item.placemark.coordinate)
                let projection = RouteSamplingEngine.projectPoint(coord, onto: plan.polylineCoordinates)
                guard projection.distanceFromRouteMeters <= maxDetourMeters else {
                    continue
                }

                let fraction = min(1.0, max(0.0, projection.distanceAlongRouteMeters / polylineLength))
                let reportedAlongMeters = plan.totalDistanceMeters * fraction
                let eta = plan.departureDate.addingTimeInterval(plan.expectedTravelTimeSeconds * fraction)
                let nearestForecast = plan.nearestForecast(forDistanceAlongRoute: reportedAlongMeters)
                let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? category.singularName
                let address = Self.formatAddress(from: item.placemark)
                let id = "\(category.rawValue)-\(name.lowercased())-\(Int(coord.latitude * 1000))-\(Int(coord.longitude * 1000))"

                found.append(
                    RouteStop(
                        id: id,
                        name: name,
                        category: category,
                        coordinate: coord,
                        address: address,
                        phoneNumber: item.phoneNumber,
                        websiteURL: item.url,
                        distanceFromRouteMeters: projection.distanceFromRouteMeters,
                        distanceAlongRouteMeters: reportedAlongMeters,
                        estimatedArrival: eta,
                        nearestForecast: nearestForecast
                    )
                )
            }
        }

        return found
    }

    /// Adds the stops that aren't in `existing` yet, in order along the route.
    static func merge(_ stops: [RouteStop], into existing: [RouteStop]) -> [RouteStop] {
        var kept = existing
        for stop in stops {
            let isDuplicate = kept.contains { existing in
                guard existing.category == stop.category else { return false }
                let sameName = existing.name.caseInsensitiveCompare(stop.name) == .orderedSame
                let dist = RouteSamplingEngine.haversineDistanceMeters(from: existing.coordinate, to: stop.coordinate)
                return (sameName && dist < 300) || dist < 60
            }
            if !isDuplicate {
                kept.append(stop)
            }
        }
        return kept.sorted { $0.distanceAlongRouteMeters < $1.distanceAlongRouteMeters }
    }

    private static func formatAddress(from placemark: MKPlacemark) -> String {
        var parts: [String] = []
        if let subThoroughfare = placemark.subThoroughfare, let thoroughfare = placemark.thoroughfare {
            parts.append("\(subThoroughfare) \(thoroughfare)")
        } else if let thoroughfare = placemark.thoroughfare {
            parts.append(thoroughfare)
        }
        if let locality = placemark.locality {
            parts.append(locality)
        }
        if let admin = placemark.administrativeArea {
            parts.append(admin)
        }
        return parts.isEmpty ? "Near route" : parts.joined(separator: ", ")
    }
}
