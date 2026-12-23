import XCTest
@testable import ForecastMyRoute

final class RouteSamplingEngineTests: XCTestCase {
    func testHaversineDistanceSanFranciscoToLosAngeles() {
        let sf = Coordinate(latitude: 37.7749, longitude: -122.4194)
        let la = Coordinate(latitude: 34.0522, longitude: -118.2437)

        let meters = RouteSamplingEngine.haversineDistanceMeters(from: sf, to: la)
        let km = meters / 1000.0
        // Straight-line distance SF to LA is ~559 km
        XCTAssertEqual(km, 559.0, accuracy: 15.0)
    }

    func testSampleWaypointsIncludesOriginDestinationAndMonotonicETAs() {
        let polyline = [
            Coordinate(latitude: 37.7749, longitude: -122.4194),
            Coordinate(latitude: 38.5816, longitude: -121.4944),
            Coordinate(latitude: 38.9399, longitude: -119.9772)
        ]
        let departure = Date(timeIntervalSince1970: 1_760_000_000)
        let duration: TimeInterval = 4 * 3600 // 4 hours
        let distance = 320_000.0

        let waypoints = RouteSamplingEngine.sampleWaypoints(
            coordinates: polyline,
            totalDistanceMeters: distance,
            expectedTravelTimeSeconds: duration,
            departureDate: departure,
            intervalMinutes: 60,
            maxWaypoints: 12,
            originName: "San Francisco",
            destinationName: "Lake Tahoe"
        )

        XCTAssertEqual(waypoints.count, 5)
        XCTAssertTrue(waypoints.first?.isOrigin == true)
        XCTAssertEqual(waypoints.first?.localityName, "San Francisco")
        XCTAssertTrue(waypoints.last?.isDestination == true)
        XCTAssertEqual(waypoints.last?.localityName, "Lake Tahoe")
        XCTAssertEqual(waypoints.last?.eta.timeIntervalSince(departure) ?? 0, duration, accuracy: 1.0)

        for idx in 1..<waypoints.count {
            XCTAssertGreaterThan(waypoints[idx].eta, waypoints[idx - 1].eta)
            XCTAssertGreaterThan(waypoints[idx].distanceFromStartMeters, waypoints[idx - 1].distanceFromStartMeters)
        }
    }

    func testProjectPointOntoPolylineFindsAccurateOffRouteDistance() {
        // Horizontal segment along latitude 38.0 from lon -122.0 to -121.0
        let polyline = [
            Coordinate(latitude: 38.0, longitude: -122.0),
            Coordinate(latitude: 38.0, longitude: -121.0)
        ]
        // Midpoint offset north by 0.01 degrees (~1,111 meters)
        let gasStation = Coordinate(latitude: 38.01, longitude: -121.5)
        let projection = RouteSamplingEngine.projectPoint(gasStation, onto: polyline)

        XCTAssertEqual(projection.distanceFromRouteMeters, 1111.0, accuracy: 50.0)
        let total = RouteSamplingEngine.cumulativeDistances(along: polyline).last ?? 0
        XCTAssertEqual(projection.distanceAlongRouteMeters, total / 2.0, accuracy: 250.0)
    }

    func testBuildColoredSegmentsEscalatesSeverityPerSpan() {
        let polyline = [
            Coordinate(latitude: 38.0, longitude: -122.0),
            Coordinate(latitude: 38.0, longitude: -121.5),
            Coordinate(latitude: 38.0, longitude: -121.0)
        ]
        let now = Date()
        let wp0 = RouteWaypoint(index: 0, coordinate: polyline[0], distanceFromStartMeters: 0, expectedTravelTimeSeconds: 0, eta: now, localityName: "Start", isOrigin: true)
        let wp1 = RouteWaypoint(index: 1, coordinate: polyline[1], distanceFromStartMeters: 50_000, expectedTravelTimeSeconds: 1800, eta: now.addingTimeInterval(1800), localityName: "Mid")
        let wp2 = RouteWaypoint(index: 2, coordinate: polyline[2], distanceFromStartMeters: 100_000, expectedTravelTimeSeconds: 3600, eta: now.addingTimeInterval(3600), localityName: "End", isDestination: true)

        let f0 = WaypointForecast(waypoint: wp0, temperatureCelsius: 20, apparentTemperatureCelsius: 20, precipitationProbability: 0, precipitationMM: 0, windSpeedKmh: 10, windGustsKmh: 15, visibilityMeters: 16000, condition: .clearSky, isDay: true, alerts: [])
        let f1 = WaypointForecast(waypoint: wp1, temperatureCelsius: 14, apparentTemperatureCelsius: 12, precipitationProbability: 85, precipitationMM: 7.5, windSpeedKmh: 30, windGustsKmh: 55, visibilityMeters: 2000, condition: .thunderstorm, isDay: true, alerts: [])
        let f2 = WaypointForecast(waypoint: wp2, temperatureCelsius: 18, apparentTemperatureCelsius: 18, precipitationProbability: 10, precipitationMM: 0, windSpeedKmh: 12, windGustsKmh: 18, visibilityMeters: 16000, condition: .mainlyClear, isDay: true, alerts: [])

        let segments = RouteSamplingEngine.buildColoredSegments(polyline: polyline, forecasts: [f0, f1, f2])
        XCTAssertEqual(segments.count, 2)
        XCTAssertEqual(segments[0].severity, .severe)
        XCTAssertEqual(segments[1].severity, .severe)
    }
}
