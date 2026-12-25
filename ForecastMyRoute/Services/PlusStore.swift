import Foundation
import Observation
import StoreKit

enum PlusFeature: String, Identifiable {
    case overview
    case routes
    case futureTrips
    case bestTime
    case fuel
    case places
    case trips
    case routeRadar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "SkylineForecast Plus"
        case .routes: return "You've used this month's free routes"
        case .futureTrips: return "Plan trips days ahead"
        case .bestTime: return "Find the best time to leave"
        case .fuel: return "See what the drive will cost"
        case .places: return "Save more places"
        case .trips: return "Save more trips"
        case .routeRadar: return "See storms along your drive"
        }
    }

    var message: String {
        switch self {
        case .overview: return "More for every drive."
        case .routes: return "Plus includes unlimited route forecasts."
        case .futureTrips: return "Free forecasts cover trips that leave within 24 hours."
        case .bestTime: return "Compare departure times and avoid the worst weather."
        case .fuel: return "Estimate fuel cost from average prices along the way, and see where to fill up."
        case .places: return "The free version keeps \(PlusStore.freeSavedPlaces) places. Plus has no limit."
        case .trips: return "The free version keeps \(PlusStore.freeSavedTrips) trip. Plus has no limit."
        case .routeRadar: return "Live radar with your whole route drawn on it."
        }
    }
}

/// Knows whether the user has Plus, and counts what the free version has used.
@MainActor
@Observable
final class PlusStore {
    /// These have to match the product IDs in App Store Connect.
    nonisolated static let productIDs = ["skylineforecast.plus.monthly", "skylineforecast.plus.yearly"]
    nonisolated static let freeRoutesPerMonth = 3
    nonisolated static let freeSavedPlaces = 3
    nonisolated static let freeSavedTrips = 1

    private struct RouteUse: Codable {
        var month: String
        var routes: [String]
    }

    private static let routeUseKey = "sf_routeUse"

    private(set) var isPlus: Bool
    /// Set this to open the subscription screen from anywhere that isn't already a sheet.
    var requestedFeature: PlusFeature?

    private let defaults: UserDefaults
    private var routeUse: RouteUse

    init(defaults: UserDefaults = .standard, isPlus: Bool = false) {
        self.defaults = defaults
        self.isPlus = isPlus
        self.routeUse = defaults.data(forKey: Self.routeUseKey)
            .flatMap { try? JSONDecoder().decode(RouteUse.self, from: $0) }
            ?? RouteUse(month: "", routes: [])
    }

    // MARK: - Subscription

    /// Runs for as long as the app does, picking up renewals and purchases made elsewhere.
    func start() async {
        await refresh()
        for await update in Transaction.updates {
            await process(update)
        }
    }

    func process(_ result: VerificationResult<Transaction>) async {
        if case .verified(let transaction) = result {
            await transaction.finish()
        }
        await refresh()
    }

    func refresh() async {
        var hasPlus = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                hasPlus = true
            }
        }
        isPlus = hasPlus
    }

    // MARK: - Free limits

    func routesLeft(now: Date = Date()) -> Int {
        max(0, Self.freeRoutesPerMonth - routes(in: now).count)
    }

    /// What the user would need Plus for to plan this drive, or nil if they can go ahead.
    func blockedFeature(
        from origin: RouteLocation,
        to destination: RouteLocation,
        departure: Date,
        now: Date = Date()
    ) -> PlusFeature? {
        if isPlus { return nil }
        // Five minutes of slack, so picking exactly 24 hours ahead still works.
        if departure > now.addingTimeInterval(24 * 3600 + 300) { return .futureTrips }
        // Checking the same drive again is free for the rest of the month.
        if routes(in: now).contains(Self.key(origin, destination)) { return nil }
        return routesLeft(now: now) == 0 ? .routes : nil
    }

    func recordRoute(from origin: RouteLocation, to destination: RouteLocation, now: Date = Date()) {
        guard !isPlus else { return }
        let key = Self.key(origin, destination)
        var used = routes(in: now)
        guard !used.contains(key) else { return }
        used.append(key)
        routeUse = RouteUse(month: Self.month(now), routes: used)
        defaults.set(try? JSONEncoder().encode(routeUse), forKey: Self.routeUseKey)
    }

    private func routes(in date: Date) -> [String] {
        routeUse.month == Self.month(date) ? routeUse.routes : []
    }

    private static func month(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)"
    }

    private static func key(_ origin: RouteLocation, _ destination: RouteLocation) -> String {
        "\(origin.coordinate.weatherKey)>\(destination.coordinate.weatherKey)"
    }
}
