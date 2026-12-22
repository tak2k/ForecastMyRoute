import Foundation
import MapKit
import UIKit

@MainActor
enum NavigationHandoffService {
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
