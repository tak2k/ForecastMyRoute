import Foundation
import Observation

/// The places saved on the Weather tab, and which one is showing.
@Observable
final class PlacesStore {
    private static let placesKey = "sf_savedPlaces"
    private static let selectedKey = "sf_selectedPlace"

    private let defaults: UserDefaults

    private(set) var places: [RouteLocation]
    /// Nil means the current location.
    private(set) var selected: RouteLocation?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.places = Self.read([RouteLocation].self, Self.placesKey, from: defaults) ?? []
        self.selected = Self.read(RouteLocation.self, Self.selectedKey, from: defaults)
    }

    func contains(_ place: RouteLocation) -> Bool {
        places.contains { $0.coordinate.weatherKey == place.coordinate.weatherKey }
    }

    func select(_ place: RouteLocation) {
        if !contains(place) {
            places.append(place)
        }
        selected = place
        save()
    }

    func selectCurrentLocation() {
        selected = nil
        save()
    }

    func remove(_ place: RouteLocation) {
        places.removeAll { $0.coordinate.weatherKey == place.coordinate.weatherKey }
        if selected?.coordinate.weatherKey == place.coordinate.weatherKey {
            selected = nil
        }
        save()
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(places), forKey: Self.placesKey)
        if let selected {
            defaults.set(try? JSONEncoder().encode(selected), forKey: Self.selectedKey)
        } else {
            defaults.removeObject(forKey: Self.selectedKey)
        }
    }

    private static func read<Value: Decodable>(_ type: Value.Type, _ key: String, from defaults: UserDefaults) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
