import Foundation

struct RouteProjection: Sendable, Equatable {
    let distanceFromRouteMeters: Double
    let distanceAlongRouteMeters: Double
}

enum RouteSamplingEngine {
    private static let earthRadiusMeters: Double = 6_371_000.0

    static func haversineDistanceMeters(from a: Coordinate, to b: Coordinate) -> Double {
        let lat1 = a.latitude * .pi / 180.0
        let lat2 = b.latitude * .pi / 180.0
        let dLat = (b.latitude - a.latitude) * .pi / 180.0
        let dLon = (b.longitude - a.longitude) * .pi / 180.0

        let sinHalfLat = sin(dLat / 2.0)
        let sinHalfLon = sin(dLon / 2.0)
        let h = sinHalfLat * sinHalfLat + cos(lat1) * cos(lat2) * sinHalfLon * sinHalfLon
        let clamped = min(1.0, max(0.0, h))
        let c = 2.0 * atan2(sqrt(clamped), sqrt(1.0 - clamped))
        return earthRadiusMeters * c
    }

    static func cumulativeDistances(along coordinates: [Coordinate]) -> [Double] {
        guard !coordinates.isEmpty else { return [] }
        var distances: [Double] = [0.0]
        distances.reserveCapacity(coordinates.count)
        for index in 1..<coordinates.count {
            let step = haversineDistanceMeters(from: coordinates[index - 1], to: coordinates[index])
            distances.append(distances[index - 1] + step)
        }
        return distances
    }

    static func sampleWaypoints(
        coordinates: [Coordinate],
        totalDistanceMeters: Double,
        expectedTravelTimeSeconds: TimeInterval,
        departureDate: Date,
        intervalMinutes: Int = 45,
        maxWaypoints: Int = 12,
        originName: String,
        destinationName: String
    ) -> [RouteWaypoint] {
        guard let first = coordinates.first, let last = coordinates.last else {
            return []
        }

        if coordinates.count == 1 || totalDistanceMeters <= 100 {
            return [
                RouteWaypoint(
                    index: 0,
                    coordinate: first,
                    distanceFromStartMeters: 0,
                    expectedTravelTimeSeconds: 0,
                    eta: departureDate,
                    localityName: originName,
                    isOrigin: true,
                    isDestination: true
                )
            ]
        }

        let cumulative = cumulativeDistances(along: coordinates)
        let polylineLength = max(cumulative.last ?? totalDistanceMeters, 1.0)
        let safeIntervalSeconds = Double(max(15, intervalMinutes)) * 60.0
        let rawSegments = Int(ceil(max(expectedTravelTimeSeconds, 60) / safeIntervalSeconds))
        let segmentCount = max(2, min(max(2, maxWaypoints - 1), max(rawSegments, 2)))

        var waypoints: [RouteWaypoint] = []
        waypoints.reserveCapacity(segmentCount + 1)

        for idx in 0...segmentCount {
            let fraction = Double(idx) / Double(segmentCount)
            let targetPolylineDist = polylineLength * fraction
            let reportedDist = totalDistanceMeters * fraction
            let elapsed = expectedTravelTimeSeconds * fraction
            let eta = departureDate.addingTimeInterval(elapsed)

            let coord: Coordinate
            if idx == 0 {
                coord = first
            } else if idx == segmentCount {
                coord = last
            } else {
                coord = interpolateCoordinate(
                    atDistance: targetPolylineDist,
                    coordinates: coordinates,
                    cumulativeDistances: cumulative
                )
            }

            let isOrigin = idx == 0
            let isDestination = idx == segmentCount
            let defaultName: String
            if isOrigin {
                defaultName = originName
            } else if isDestination {
                defaultName = destinationName
            } else {
                defaultName = "Checkpoint \(idx)"
            }

            waypoints.append(
                RouteWaypoint(
                    index: idx,
                    coordinate: coord,
                    distanceFromStartMeters: reportedDist,
                    expectedTravelTimeSeconds: elapsed,
                    eta: eta,
                    localityName: defaultName,
                    isOrigin: isOrigin,
                    isDestination: isDestination
                )
            )
        }

        return waypoints
    }

    static func interpolateCoordinate(
        atDistance targetDistance: Double,
        coordinates: [Coordinate],
        cumulativeDistances: [Double]
    ) -> Coordinate {
        guard !coordinates.isEmpty, coordinates.count == cumulativeDistances.count else {
            return coordinates.first ?? Coordinate(latitude: 0, longitude: 0)
        }
        if targetDistance <= 0 { return coordinates[0] }
        if let total = cumulativeDistances.last, targetDistance >= total {
            return coordinates[coordinates.count - 1]
        }

        var low = 0
        var high = cumulativeDistances.count - 1
        while low + 1 < high {
            let mid = (low + high) / 2
            if cumulativeDistances[mid] <= targetDistance {
                low = mid
            } else {
                high = mid
            }
        }

        let startDist = cumulativeDistances[low]
        let endDist = cumulativeDistances[high]
        let span = max(endDist - startDist, 1e-6)
        let t = min(1.0, max(0.0, (targetDistance - startDist) / span))

        let a = coordinates[low]
        let b = coordinates[high]
        return Coordinate(
            latitude: a.latitude + (b.latitude - a.latitude) * t,
            longitude: a.longitude + (b.longitude - a.longitude) * t
        )
    }

    static func buildColoredSegments(
        polyline: [Coordinate],
        forecasts: [WaypointForecast]
    ) -> [RouteSegment] {
        guard polyline.count >= 2 else { return [] }
        guard forecasts.count >= 2 else {
            return [RouteSegment(id: 0, coordinates: polyline, severity: forecasts.first?.effectiveSeverity ?? .clear)]
        }

        let cumulative = cumulativeDistances(along: polyline)
        let totalPolyDist = max(cumulative.last ?? 1.0, 1.0)
        let totalForecastDist = max(forecasts.last?.waypoint.distanceFromStartMeters ?? totalPolyDist, 1.0)

        var segments: [RouteSegment] = []
        segments.reserveCapacity(forecasts.count - 1)

        for i in 0..<(forecasts.count - 1) {
            let startFrac = forecasts[i].waypoint.distanceFromStartMeters / totalForecastDist
            let endFrac = forecasts[i + 1].waypoint.distanceFromStartMeters / totalForecastDist
            let startPolyDist = startFrac * totalPolyDist
            let endPolyDist = endFrac * totalPolyDist

            var segCoords: [Coordinate] = [
                interpolateCoordinate(atDistance: startPolyDist, coordinates: polyline, cumulativeDistances: cumulative)
            ]

            for idx in 0..<polyline.count {
                let d = cumulative[idx]
                if d > startPolyDist && d < endPolyDist {
                    segCoords.append(polyline[idx])
                }
            }

            segCoords.append(
                interpolateCoordinate(atDistance: endPolyDist, coordinates: polyline, cumulativeDistances: cumulative)
            )

            let severity = max(forecasts[i].effectiveSeverity, forecasts[i + 1].effectiveSeverity)
            segments.append(RouteSegment(id: i, coordinates: segCoords, severity: severity))
        }

        return segments
    }

    static func projectPoint(_ point: Coordinate, onto polyline: [Coordinate]) -> RouteProjection {
        guard !polyline.isEmpty else {
            return RouteProjection(distanceFromRouteMeters: .greatestFiniteMagnitude, distanceAlongRouteMeters: 0)
        }
        if polyline.count == 1 {
            return RouteProjection(
                distanceFromRouteMeters: haversineDistanceMeters(from: point, to: polyline[0]),
                distanceAlongRouteMeters: 0
            )
        }

        let cumulative = cumulativeDistances(along: polyline)
        let refLatRad = point.latitude * .pi / 180.0
        let metersPerDegLat = 111_132.92
        let metersPerDegLon = max(1.0, 111_412.84 * cos(refLatRad))

        var bestDistance = Double.greatestFiniteMagnitude
        var bestAlong = 0.0

        for idx in 0..<(polyline.count - 1) {
            let a = polyline[idx]
            let b = polyline[idx + 1]

            let ax = (a.longitude - point.longitude) * metersPerDegLon
            let ay = (a.latitude - point.latitude) * metersPerDegLat
            let bx = (b.longitude - point.longitude) * metersPerDegLon
            let by = (b.latitude - point.latitude) * metersPerDegLat

            let dx = bx - ax
            let dy = by - ay
            let lenSq = dx * dx + dy * dy

            let t: Double
            if lenSq <= 1e-6 {
                t = 0.0
            } else {
                t = min(1.0, max(0.0, -(ax * dx + ay * dy) / lenSq))
            }

            let projX = ax + t * dx
            let projY = ay + t * dy
            let dist = hypot(projX, projY)

            if dist < bestDistance {
                bestDistance = dist
                let segLength = cumulative[idx + 1] - cumulative[idx]
                bestAlong = cumulative[idx] + t * segLength
            }
        }

        return RouteProjection(
            distanceFromRouteMeters: bestDistance,
            distanceAlongRouteMeters: bestAlong
        )
    }

    static func sampleSearchCenters(
        along polyline: [Coordinate],
        maxCenters: Int = 6
    ) -> [Coordinate] {
        guard !polyline.isEmpty else { return [] }
        if polyline.count == 1 { return polyline }

        let cumulative = cumulativeDistances(along: polyline)
        guard let total = cumulative.last, total > 0 else {
            return [polyline[0]]
        }

        let desiredSpacingMeters = 45_000.0
        let computedCount = max(2, min(maxCenters, Int(ceil(total / desiredSpacingMeters)) + 1))

        var centers: [Coordinate] = []
        centers.reserveCapacity(computedCount)
        for idx in 0..<computedCount {
            let fraction = computedCount == 1 ? 0.5 : Double(idx) / Double(computedCount - 1)
            let clampedFraction = min(0.95, max(0.05, fraction))
            let dist = total * clampedFraction
            centers.append(
                interpolateCoordinate(atDistance: dist, coordinates: polyline, cumulativeDistances: cumulative)
            )
        }
        return centers
    }
}
