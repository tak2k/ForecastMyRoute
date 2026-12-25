import XCTest
@testable import ForecastMyRoute

@MainActor
final class PlusAndFuelTests: XCTestCase {
    private let suite = "PlusAndFuelTests"
    private var defaults: UserDefaults!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    func testThreeFreeRoutesAMonthAndRepeatsAreFree() throws {
        let plus = PlusStore(defaults: defaults)
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-10T12:00:00Z"))
        let home = place(30)

        for latitude in [31.0, 32, 33] {
            XCTAssertNil(plus.blockedFeature(from: home, to: place(latitude), departure: now, now: now))
            plus.recordRoute(from: home, to: place(latitude), now: now)
            plus.recordRoute(from: home, to: place(latitude), now: now)
        }
        XCTAssertEqual(plus.routesLeft(now: now), 0)
        XCTAssertNil(plus.blockedFeature(from: home, to: place(31), departure: now, now: now))

        // The count survives closing the app, and starts over the next month.
        let reopened = PlusStore(defaults: defaults)
        XCTAssertEqual(reopened.blockedFeature(from: home, to: place(34), departure: now, now: now), .routes)
        let nextMonth = now.addingTimeInterval(31 * 86_400)
        XCTAssertNil(reopened.blockedFeature(from: home, to: place(34), departure: nextMonth, now: nextMonth))
    }

    func testLaterDeparturesNeedPlus() {
        let now = Date()
        let later = now.addingTimeInterval(3 * 86_400)
        let free = PlusStore(defaults: defaults)
        XCTAssertEqual(free.blockedFeature(from: place(30), to: place(31), departure: later, now: now), .futureTrips)
        let paid = PlusStore(defaults: defaults, isPlus: true)
        XCTAssertNil(paid.blockedFeature(from: place(30), to: place(31), departure: later, now: now))
    }

    func testStatePriceFallsBackToItsRegion() throws {
        let prices = try samplePrices()
        XCTAssertEqual(prices.average(for: .regular, inState: "FL"), .init(area: "Florida", dollarsPerGallon: 3))
        XCTAssertEqual(prices.average(for: .diesel, inState: "FL"), .init(area: "Lower Atlantic", dollarsPerGallon: 4))
        XCTAssertEqual(prices.average(for: .regular, inState: "TN"), .init(area: "Midwest", dollarsPerGallon: 2.5))
        XCTAssertNil(prices.average(for: .regular, inState: "ON"))
    }

    func testTypedNumbers() {
        XCTAssertEqual(NumberField.parse("27.5", in: 1...150), 27.5)
        XCTAssertEqual(NumberField.parse(" 27,46 ", in: 1...150), 27.5)
        for bad in ["", "0", "500", "abc", "-5"] {
            XCTAssertNil(NumberField.parse(bad, in: 1...150))
        }
    }

    func testFuelEstimate() throws {
        let mile = 1609.344
        let waypoints = [
            waypoint(0, miles: 0, state: "FL"),
            waypoint(1, miles: 200, state: "TN"),
            waypoint(2, miles: 400, state: nil)
        ]
        let estimate = try XCTUnwrap(FuelPlanner.estimate(
            waypoints: waypoints,
            totalMeters: 400 * mile,
            milesPerGallon: 20,
            tankGallons: 10,
            grade: .regular,
            prices: samplePrices(),
            gasStations: [station("Early", miles: 100), station("Close", miles: 150), station("Too far", miles: 170)]
        ))

        XCTAssertEqual(estimate.gallons, 20, accuracy: 0.001)
        // 100 miles at $3, 200 at $2.50 and the last 100 without a price.
        XCTAssertEqual(estimate.cost, 5 * 3 + 10 * 2.5, accuracy: 0.001)
        XCTAssertEqual(estimate.unpricedMeters, 100 * mile, accuracy: 1)
        XCTAssertEqual(estimate.areas.map(\.name), ["Florida", "Midwest"])
        // 160 usable miles: the station at 150, then 310.
        XCTAssertEqual(estimate.fillUps.map(\.stationName), ["Close", nil])
        XCTAssertEqual(estimate.fillUps[1].distanceMeters, 310 * mile, accuracy: 1)
        XCTAssertTrue(try XCTUnwrap(FuelPlanner.priceTip(for: estimate.areas)).contains("50¢ less"))
        XCTAssertNil(FuelPlanner.priceTip(for: [estimate.areas[0]]))
    }

    func testAddedGasStationsReplaceSuggestions() throws {
        func fillUps(_ stations: [RouteStop], added: [PlannedStop]) throws -> [FuelEstimate.FillUp] {
            try XCTUnwrap(FuelPlanner.estimate(
                waypoints: [waypoint(0, miles: 0, state: "FL"), waypoint(1, miles: 400, state: "FL")],
                totalMeters: 400 * 1609.344,
                milesPerGallon: 20,
                tankGallons: 10,
                grade: .regular,
                prices: samplePrices(),
                gasStations: stations,
                plannedStops: added
            )).fillUps
        }

        // 160 usable miles. The station nearer the road wins over one a few miles further on.
        let stations = [station("Easy", miles: 145), station("Far off", miles: 150, off: 2)]
        XCTAssertEqual(try fillUps(stations, added: []).map(\.stationName), ["Easy", nil])

        // The detour put it just past 160 miles, and it still counts. The next one is worked out from there.
        let added = PlannedStop(station("Mine", miles: 163))
        let result = try fillUps(stations + [station("Next", miles: 320)], added: [added])
        XCTAssertEqual(result.map(\.addedStop?.name), ["Mine", nil])
        XCTAssertEqual(result.map(\.station?.name), [nil, "Next"])

        // Food stops don't fill the tank.
        let diner = RouteStop(
            id: "Diner", name: "Diner", category: .restaurant, coordinate: Coordinate(latitude: 30, longitude: -90),
            address: "", phoneNumber: nil, websiteURL: nil, distanceFromRouteMeters: 0,
            distanceAlongRouteMeters: 150 * 1609.344, estimatedArrival: Date(), nearestForecast: nil
        )
        XCTAssertEqual(try fillUps([], added: [PlannedStop(diner)]).map(\.stationName), [nil, nil])
    }

    private func samplePrices() throws -> GasPrices {
        let json = """
        {"week": "2026-12-21", "prices": {
          "SFL": {"regular": 3.0}, "R1Z": {"regular": 3.1, "diesel": 4.0}, "R20": {"regular": 2.5}
        }}
        """
        return try JSONDecoder().decode(GasPrices.self, from: Data(json.utf8))
    }

    private func place(_ latitude: Double) -> RouteLocation {
        RouteLocation(name: "\(latitude)", subtitle: "", coordinate: Coordinate(latitude: latitude, longitude: -90))
    }

    private func waypoint(_ index: Int, miles: Double, state: String?) -> RouteWaypoint {
        RouteWaypoint(
            index: index,
            coordinate: Coordinate(latitude: 30, longitude: -90),
            distanceFromStartMeters: miles * 1609.344,
            expectedTravelTimeSeconds: 0,
            eta: Date(),
            localityName: "Stop \(index)",
            stateCode: state
        )
    }

    private func station(_ name: String, miles: Double, off: Double = 0) -> RouteStop {
        RouteStop(
            id: name,
            name: name,
            category: .gasStation,
            coordinate: Coordinate(latitude: 30, longitude: -90),
            address: "",
            phoneNumber: nil,
            websiteURL: nil,
            distanceFromRouteMeters: off * 1609.344,
            distanceAlongRouteMeters: miles * 1609.344,
            estimatedArrival: Date(),
            nearestForecast: nil
        )
    }
}
