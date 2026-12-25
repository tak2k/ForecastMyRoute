import Foundation
import MapKit
import UIKit

@MainActor
enum NavigationHandoffService {
    /// Apple Maps accepts a drive with stops from other apps since iOS 18.4.
    static var appleMapsTakesStops: Bool {
        if #available(iOS 18.4, *) { return true }
        return false
    }

    /// Opens the whole drive, with its stops, in the user's maps app.
    static func openDrive(_ plan: RoutePlan, preferredApp: PreferredMapsApp) {
        // Without a fixed start, the maps app begins from where the user really is.
        let origin = plan.origin.subtitle == "Current Location" ? nil : plan.origin
        guard !plan.stops.isEmpty else {
            openDirections(
                from: origin,
                to: plan.destination.coordinate,
                destinationName: plan.destination.displayTitle,
                preferredApp: preferredApp
            )
            return
        }

        let hasGoogleMaps = URL(string: "comgooglemaps://").map { UIApplication.shared.canOpenURL($0) } ?? false
        if preferredApp == .googleMaps && hasGoogleMaps {
            open(googleMapsURL(for: plan, origin: origin))
        } else if appleMapsTakesStops {
            open(appleMapsURL(for: plan, origin: origin))
        } else if let first = plan.stops.first {
            openInAppleMaps(from: origin, to: first.coordinate, destinationName: first.name)
        }
    }

    static func appleMapsURL(for plan: RoutePlan, origin: RouteLocation?) -> URL? {
        var components = URLComponents(string: "https://maps.apple.com/directions")
        var items = origin.map { [URLQueryItem(name: "source", value: text($0.coordinate))] } ?? []
        items += plan.stops.map { URLQueryItem(name: "waypoint", value: text($0.coordinate)) }
        items.append(URLQueryItem(name: "destination", value: text(plan.destination.coordinate)))
        items.append(URLQueryItem(name: "mode", value: "driving"))
        components?.queryItems = items
        return components?.url
    }

    static func googleMapsURL(for plan: RoutePlan, origin: RouteLocation?) -> URL? {
        var components = URLComponents(string: "https://www.google.com/maps/dir/")
        var items = [URLQueryItem(name: "api", value: "1")]
        if let origin {
            items.append(URLQueryItem(name: "origin", value: text(origin.coordinate)))
        }
        items.append(URLQueryItem(name: "destination", value: text(plan.destination.coordinate)))
        items.append(URLQueryItem(name: "waypoints", value: plan.stops.map { text($0.coordinate) }.joined(separator: "|")))
        items.append(URLQueryItem(name: "travelmode", value: "driving"))
        components?.queryItems = items
        return components?.url
    }

    private static func text(_ coordinate: Coordinate) -> String {
        "\(coordinate.latitude),\(coordinate.longitude)"
    }

    private static func open(_ url: URL?) {
        if let url { UIApplication.shared.open(url) }
    }

    static func openDirections(
        from origin: RouteLocation? = nil,
        to destination: Coordinate,
        destinationName: String,
        preferredApp: PreferredMapsApp
    ) {
        switch preferredApp {
        case .googleMaps:
            if openInGoogleMaps(from: origin?.coordinate, to: destination) {
                return
            }
            openInAppleMaps(from: origin, to: destination, destinationName: destinationName)
        case .appleMaps:
            openInAppleMaps(from: origin, to: destination, destinationName: destinationName)
        }
    }

    private static func openInAppleMaps(
        from origin: RouteLocation?,
        to destination: Coordinate,
        destinationName: String
    ) {
        let destPlacemark = MKPlacemark(coordinate: destination.clCoordinate)
        let destItem = MKMapItem(placemark: destPlacemark)
        destItem.name = destinationName

        var items: [MKMapItem] = []
        if let origin {
            let sourcePlacemark = MKPlacemark(coordinate: origin.coordinate.clCoordinate)
            let sourceItem = MKMapItem(placemark: sourcePlacemark)
            sourceItem.name = origin.displayTitle
            items.append(sourceItem)
        }
        items.append(destItem)

        MKMapItem.openMaps(
            with: items,
            launchOptions: [
                MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
            ]
        )
    }

    @discardableResult
    private static func openInGoogleMaps(
        from origin: Coordinate?,
        to destination: Coordinate
    ) -> Bool {
        var queryItems = [
            URLQueryItem(name: "daddr", value: "\(destination.latitude),\(destination.longitude)"),
            URLQueryItem(name: "directionsmode", value: "driving")
        ]
        if let origin {
            queryItems.insert(
                URLQueryItem(name: "saddr", value: "\(origin.latitude),\(origin.longitude)"),
                at: 0
            )
        }

        var components = URLComponents(string: "comgooglemaps://")
        components?.queryItems = queryItems

        guard let url = components?.url, UIApplication.shared.canOpenURL(url) else {
            return false
        }
        UIApplication.shared.open(url)
        return true
    }
}
