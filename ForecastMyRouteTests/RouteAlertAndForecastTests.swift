import XCTest
@testable import ForecastMyRoute

final class RouteAlertAndForecastTests: XCTestCase {
    private let start = ISO8601DateFormatter().date(from: "2026-12-22T12:00:00Z")!

    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    // MARK: - Alert timing

    func testAlertUsesEventTimesInsteadOfMessageTimes() throws {
        let alerts = try NWSAlertService.parseAlerts(from: Data(Self.galeWatchJSON.utf8))
        let alert = try XCTUnwrap(alerts.first)
        let formatter = ISO8601DateFormatter()

        XCTAssertEqual(alert.effective, formatter.date(from: "2026-12-24T18:00:00Z"))
        XCTAssertEqual(alert.expires, formatter.date(from: "2026-12-26T06:00:00Z"))

        // The message expires early on Dec 23 (UTC), but the event is still going on Dec 25.
        let duringEvent = formatter.date(from: "2026-12-25T12:00:00Z")!
        XCTAssertTrue(alert.overlaps(start: duringEvent, end: duringEvent.addingTimeInterval(3600)))

        // The message is already out on Dec 22, but the event hasn't started.
        let beforeEvent = formatter.date(from: "2026-12-22T18:00:00Z")!
        XCTAssertFalse(alert.overlaps(start: beforeEvent, end: beforeEvent.addingTimeInterval(3600)))
    }

    // MARK: - Alert location

    func testAlertOnlyAffectsTheCheckpointItWasIssuedFor() throws {
        let waypoints = [makeWaypoint(0), makeWaypoint(1)]
        let forecasts = try XCTUnwrap(RouteForecastBuilder.buildForecasts(
            waypoints: waypoints,
            hourly: clearHours(count: 2, hours: 4),
            departureOffsetSeconds: 0,
            alertsByWaypointID: [waypoints[1].id: [makeAlert(from: 0, to: 4)]]
        ))

        XCTAssertEqual(forecasts[0].effectiveSeverity, .clear)
        XCTAssertEqual(forecasts[1].effectiveSeverity, .severe)
        XCTAssertEqual(RouteForecastBuilder.uniqueAlerts(in: forecasts).count, 1)
    }

    // MARK: - Best time to leave

    func testDepartureComparisonAvoidsActiveAlert() {
        let waypoints = [makeWaypoint(0), makeWaypoint(1)]
        let comparisons = RouteForecastBuilder.buildDepartureComparisons(
            waypoints: waypoints,
            hourly: clearHours(count: 2, hours: 8),
            baseDeparture: start,
            totalDuration: 3600,
            offsetsHours: [0, 6],
            alertsByWaypointID: [waypoints[1].id: [makeAlert(from: 0, to: 3)]]
        )

        XCTAssertEqual(comparisons.map(\.worstSeverity), [.severe, .clear])
        XCTAssertLessThan(comparisons[0].safetyScore, comparisons[1].safetyScore)
        XCTAssertEqual(comparisons[0].summary, "Winter Storm Warning along part of the route")
    }

    // MARK: - Forecast range

    func testDeparturesPastTheForecastAreNotGuessed() {
        let waypoints = [makeWaypoint(0)]
        let hourly = clearHours(count: 1, hours: 4)

        XCTAssertNil(RouteForecastBuilder.buildForecasts(
            waypoints: waypoints,
            hourly: hourly,
            departureOffsetSeconds: 24 * 3600,
            alertsByWaypointID: [:]
        ))

        let comparisons = RouteForecastBuilder.buildDepartureComparisons(
            waypoints: waypoints,
            hourly: hourly,
            baseDeparture: start,
            totalDuration: 0,
            offsetsHours: [0, 2, 24]
        )
        XCTAssertEqual(comparisons.map(\.offsetHours), [0, 2])
    }

    // MARK: - Failed alert checks

    func testAlertServerErrorIsReportedAsFailedCheck() async {
        let lookup = await lookUpAlerts(status: 500, body: "")
        XCTAssertTrue(lookup.checkFailed)
    }

    func testPointOutsideUSIsNotAFailedCheck() async {
        let lookup = await lookUpAlerts(status: 400, body: "{}")
        XCTAssertFalse(lookup.checkFailed)
    }

    func testAlertsAreKeptWithTheirCheckpoint() async {
        let waypoint = makeWaypoint(0)
        let lookup = await lookUpAlerts(for: waypoint, status: 200, body: Self.galeWatchJSON)
        XCTAssertFalse(lookup.checkFailed)
        XCTAssertEqual(lookup.alertsByWaypointID[waypoint.id]?.map(\.event), ["Gale Watch"])
    }

    // MARK: - Helpers

    private func lookUpAlerts(
        for waypoint: RouteWaypoint? = nil,
        status: Int,
        body: String
    ) async -> RouteAlertLookup {
        StubURLProtocol.handler = { _ in (status, Data(body.utf8)) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let service = NWSAlertService(session: URLSession(configuration: configuration))
        return await service.fetchAlerts(for: [waypoint ?? makeWaypoint(0)])
    }

    private func makeWaypoint(_ index: Int) -> RouteWaypoint {
        RouteWaypoint(
            index: index,
            coordinate: Coordinate(latitude: 38.0, longitude: -121.0 + Double(index)),
            distanceFromStartMeters: Double(index) * 90_000,
            expectedTravelTimeSeconds: Double(index) * 3600,
            eta: start.addingTimeInterval(Double(index) * 3600),
            localityName: "Point \(index)"
        )
    }

    private func makeAlert(from startHour: Double, to endHour: Double) -> WeatherAlert {
        WeatherAlert(
            id: "storm",
            event: "Winter Storm Warning",
            severity: .severe,
            headline: "Heavy snow",
            descriptionText: "",
            instruction: nil,
            areaDescription: "Sierra",
            effective: start.addingTimeInterval(startHour * 3600),
            expires: start.addingTimeInterval(endHour * 3600)
        )
    }

    private func clearHours(count: Int, hours: Int) -> [[HourlyConditions]] {
        let place = (0..<hours).map { hour in
            HourlyConditions(
                date: start.addingTimeInterval(Double(hour) * 3600),
                temperatureCelsius: 15,
                apparentTemperatureCelsius: 15,
                precipitationProbability: 0,
                precipitationMM: 0,
                windSpeedKmh: 5,
                windGustsKmh: 10,
                visibilityMeters: 16000,
                condition: .clearSky,
                isDay: true
            )
        }
        return Array(repeating: place, count: count)
    }

    private static let galeWatchJSON = """
    {"features": [{"id": "gale", "properties": {
      "event": "Gale Watch",
      "severity": "Moderate",
      "effective": "2026-12-22T10:45:00-05:00",
      "onset": "2026-12-24T13:00:00-05:00",
      "expires": "2026-12-22T22:45:00-05:00",
      "ends": "2026-12-26T01:00:00-05:00"
    }}]}
    """
}

private final class StubURLProtocol: URLProtocol {
    static var handler: ((URLRequest) -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        let (status, data) = handler(request)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
