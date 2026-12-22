import CoreLocation
import Foundation
import Observation

@MainActor
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    var authorizationStatus: CLAuthorizationStatus
    var currentCoordinate: Coordinate?
    var currentLocationName: String = "Current Location"
    var isLocating: Bool = false

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    var hasLocationPermission: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    func requestLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            isLocating = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            isLocating = true
            manager.requestLocation()
        default:
            isLocating = false
        }
    }

    var currentRouteLocation: RouteLocation? {
        guard let coordinate = currentCoordinate else { return nil }
        return RouteLocation(
            name: currentLocationName,
            subtitle: "Current Location",
            coordinate: coordinate
        )
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.isLocating = true
                self.manager.requestLocation()
            } else {
                self.isLocating = false
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        let coord = Coordinate(latest.coordinate)
        Task { @MainActor in
            self.currentCoordinate = coord
            self.isLocating = false
            await self.updateCurrentLocationName(for: latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLocating = false
        }
    }

    private func updateCurrentLocationName(for location: CLLocation) async {
        let geocoder = CLGeocoder()
        if let placemark = try? await geocoder.reverseGeocodeLocation(location).first {
            let formatted = RouteService.formatLocality(from: placemark)
            if !formatted.isEmpty {
                self.currentLocationName = formatted
            }
        }
    }
}
