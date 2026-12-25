import Foundation

/// What the app tells its widgets: which place to show, and in which units.
struct WidgetPlace: Codable, Equatable, Sendable {
    static let appGroup = "group.com.tak2k.forecastmyroute"
    private static let key = "sf_widgetPlace"

    let name: String
    let latitude: Double
    let longitude: Double
    let timeZoneIdentifier: String
    let usesFahrenheit: Bool

    var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }

    /// About a kilometer, so small GPS changes don't count as a new place.
    var locationKey: String { String(format: "%.2f,%.2f", latitude, longitude) }

    static func load(from defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) -> WidgetPlace? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetPlace.self, from: $0) }
    }

    /// Returns whether widgets would look different now.
    @discardableResult
    func save(to defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) -> Bool {
        let previous = Self.load(from: defaults)
        guard let defaults, previous != self else { return false }
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
        return previous?.locationKey != locationKey
            || previous?.name != name
            || previous?.usesFahrenheit != usesFahrenheit
    }
}
