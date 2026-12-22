import Foundation
import MapKit
import SwiftUI

enum StopCategory: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case gasStation
    case restaurant
    case hotel

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .gasStation: return "Gas Stations"
        case .restaurant: return "Restaurants"
        case .hotel: return "Hotels"
        }
    }

    var singularName: String {
        switch self {
        case .gasStation: return "Gas Station"
        case .restaurant: return "Restaurant"
        case .hotel: return "Hotel"
        }
    }

    var shortName: String {
        switch self {
        case .gasStation: return "Gas"
        case .restaurant: return "Food"
        case .hotel: return "Hotels"
        }
    }

    var sfSymbol: String {
        switch self {
        case .gasStation: return "fuelpump.fill"
        case .restaurant: return "fork.knife"
        case .hotel: return "bed.double.fill"
        }
    }

    var bsVariant: BSVariant {
        switch self {
        case .gasStation: return .success
        case .restaurant: return .warning
        case .hotel: return .primary
        }
    }

    var tintColor: Color {
        switch self {
        case .gasStation: return BSColor.success
        case .restaurant: return BSColor.orange
        case .hotel: return BSColor.indigo
        }
    }

    var poiCategories: [MKPointOfInterestCategory] {
        switch self {
        case .gasStation: return [.gasStation]
        case .restaurant: return [.restaurant, .cafe, .bakery]
        case .hotel: return [.hotel]
        }
    }

    var searchTerm: String {
        switch self {
        case .gasStation: return "Gas Station"
        case .restaurant: return "Restaurant"
        case .hotel: return "Hotel"
        }
    }
}

struct RouteStop: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let category: StopCategory
    let coordinate: Coordinate
    let address: String
    let phoneNumber: String?
    let websiteURL: URL?
    let distanceFromRouteMeters: Double
    let distanceAlongRouteMeters: Double
    let estimatedArrival: Date
    let nearestForecast: WaypointForecast?
}
