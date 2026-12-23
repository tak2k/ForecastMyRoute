import Foundation

struct FuelEstimate: Equatable, Sendable {
    struct Area: Equatable, Sendable {
        let name: String
        let dollarsPerGallon: Double
        /// The first checkpoint in this area.
        let startsNear: String
    }

    struct FillUp: Equatable, Sendable {
        let distanceMeters: Double
        /// A gas station already found on the route, when there is one close enough.
        let stationName: String?
        let near: String
    }

    let gallons: Double
    let cost: Double
    /// Part of the drive with no price data, such as outside the US. Not included in `cost`.
    let unpricedMeters: Double
    let areas: [Area]
    let fillUps: [FillUp]
}

enum FuelPlanner {
    private static let metersPerMile = 1609.344
    /// Suggest filling up with a fifth of the tank left.
    private static let usableTank = 0.8
    private static let stationSearchMeters = 40 * metersPerMile

    /// Assumes the drive starts with a full tank. Returns nil when no part of it has a price.
    static func estimate(
        waypoints: [RouteWaypoint],
        totalMeters: Double,
        milesPerGallon: Double,
        tankGallons: Double,
        grade: FuelGrade,
        prices: GasPrices,
        gasStations: [RouteStop]
    ) -> FuelEstimate? {
        guard waypoints.count > 1, milesPerGallon > 0, tankGallons > 0 else { return nil }

        var cost = 0.0
        var unpricedMeters = 0.0
        var areas: [FuelEstimate.Area] = []

        for (index, waypoint) in waypoints.enumerated() {
            // Each checkpoint stands for the road halfway to its neighbors.
            let here = waypoint.distanceFromStartMeters
            let start = index == 0 ? 0 : (waypoints[index - 1].distanceFromStartMeters + here) / 2
            let end = index == waypoints.count - 1
                ? totalMeters
                : (here + waypoints[index + 1].distanceFromStartMeters) / 2
            let meters = max(0, end - start)

            guard let state = waypoint.stateCode, let average = prices.average(for: grade, inState: state) else {
                unpricedMeters += meters
                continue
            }
            cost += meters / metersPerMile / milesPerGallon * average.dollarsPerGallon
            if areas.last?.name != average.area {
                areas.append(FuelEstimate.Area(
                    name: average.area,
                    dollarsPerGallon: average.dollarsPerGallon,
                    startsNear: waypoint.localityName
                ))
            }
        }
        guard !areas.isEmpty else { return nil }

        return FuelEstimate(
            gallons: totalMeters / metersPerMile / milesPerGallon,
            cost: cost,
            unpricedMeters: unpricedMeters,
            areas: areas,
            fillUps: fillUps(
                waypoints: waypoints,
                totalMeters: totalMeters,
                rangeMeters: tankGallons * usableTank * milesPerGallon * metersPerMile,
                gasStations: gasStations
            )
        )
    }

    private static func fillUps(
        waypoints: [RouteWaypoint],
        totalMeters: Double,
        rangeMeters: Double,
        gasStations: [RouteStop]
    ) -> [FuelEstimate.FillUp] {
        var result: [FuelEstimate.FillUp] = []
        var position = rangeMeters

        while position < totalMeters {
            let limit = position
            let station = gasStations
                .filter { ((limit - stationSearchMeters)...limit).contains($0.distanceAlongRouteMeters) }
                .max { $0.distanceAlongRouteMeters < $1.distanceAlongRouteMeters }
            let stop = station?.distanceAlongRouteMeters ?? limit
            let nearest = waypoints.min {
                abs($0.distanceFromStartMeters - stop) < abs($1.distanceFromStartMeters - stop)
            }
            result.append(FuelEstimate.FillUp(
                distanceMeters: stop,
                stationName: station?.name,
                near: nearest?.localityName ?? ""
            ))
            // Range counts from where the tank was really filled.
            position = stop + rangeMeters
        }
        return result
    }

    /// Points out a real price difference between areas, or nil when it's under 10 cents.
    static func priceTip(for areas: [FuelEstimate.Area]) -> String? {
        guard let first = areas.first, let cheapest = areas.min(by: { $0.dollarsPerGallon < $1.dollarsPerGallon }) else {
            return nil
        }
        let saving = Int(((first.dollarsPerGallon - cheapest.dollarsPerGallon) * 100).rounded())
        if saving >= 10 {
            return "The \(cheapest.name) average is \(saving)¢ less a gallon than the \(first.name) average. You reach that area around \(cheapest.startsNear)."
        }
        let highest = areas.map(\.dollarsPerGallon).max() ?? first.dollarsPerGallon
        let increase = Int(((highest - first.dollarsPerGallon) * 100).rounded())
        return increase >= 10
            ? "Average prices are up to \(increase)¢ a gallon higher later in the drive, so fill up before you go."
            : nil
    }
}
