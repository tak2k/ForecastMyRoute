import CoreLocation
import Foundation
import MapKit

protocol StopSearching: Sendable {
    func searchStops(
        for plan: RoutePlan,
        categories: Set<StopCategory>,
        maxDetourMeters: Double
    ) async -> [RouteStop]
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
            maxCenters: 6
        )
        let searchSpanDelta = max(0.08, min(0.35, (maxDetourMeters * 2.5) / 111_000.0))
        let cumulative = RouteSamplingEngine.cumulativeDistances(along: plan.polylineCoordinates)
        let polylineLength = max(cumulative.last ?? plan.totalDistanceMeters, 1.0)

        var rawStops: [RouteStop] = []

        for category in StopCategory.allCases where categories.contains(category) {
            if Task.isCancelled { break }
            let categoryStops = await searchCategory(
                category,
                centers: searchCenters,
                spanDelta: searchSpanDelta,
                plan: plan,
                polylineLength: polylineLength,
                maxDetourMeters: maxDetourMeters
            )
            rawStops.append(contentsOf: categoryStops)
        }

        let deduplicated = deduplicateStops(rawStops)
        return deduplicated.sorted { $0.distanceAlongRouteMeters < $1.distanceAlongRouteMeters }
    }

    private func searchCategory(
        _ category: StopCategory,
        centers: [Coordinate],
        spanDelta: Double,
        plan: RoutePlan,
        polylineLength: Double,
        maxDetourMeters: Double
    ) async -> [RouteStop] {
        var found: [RouteStop] = []

        for center in centers {
            if Task.isCancelled { break }

            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = category.searchTerm
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.poiCategories)
            request.resultTypes = .pointOfInterest
            request.region = MKCoordinateRegion(
                center: center.clCoordinate,
                span: MKCoordinateSpan(latitudeDelta: spanDelta, longitudeDelta: spanDelta)
            )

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

    private func deduplicateStops(_ stops: [RouteStop]) -> [RouteStop] {
        var kept: [RouteStop] = []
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
        return kept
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
