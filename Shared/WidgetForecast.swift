import Foundation

/// A forecast small enough to keep, so a widget can carry on when a download fails.
struct WidgetForecast: Codable, Equatable, Sendable {
    struct Hour: Codable, Equatable, Sendable {
        let date: Date
        let celsius: Double
        let symbol: String
        let condition: String
        let rainChance: Int
    }

    struct Day: Codable, Equatable, Sendable {
        let date: Date
        let lowCelsius: Double
        let highCelsius: Double
        let symbol: String
        let rainChance: Int
    }

    struct Alert: Codable, Equatable, Sendable {
        let name: String
        let rank: Int
        let ends: Date?
    }

    private static let key = "sf_widgetForecast"

    let locationKey: String
    let fetchedAt: Date
    let hours: [Hour]
    let days: [Day]
    /// Most severe first. Nil when alerts couldn't be checked.
    var alerts: [Alert]?

    /// The hour that is under way at this time.
    func hour(at date: Date) -> Hour? {
        hours.last { $0.date <= date && date < $0.date.addingTimeInterval(3600) }
    }

    func hours(after date: Date, count: Int) -> [Hour] {
        Array(hours.filter { $0.date > date }.prefix(count))
    }

    func day(at date: Date) -> Day? {
        days.last { $0.date <= date }
    }

    /// The day under way at this time and the ones after it.
    func days(from date: Date, count: Int) -> [Day] {
        guard let today = day(at: date) else { return [] }
        return Array(days.filter { $0.date >= today.date }.prefix(count))
    }

    /// The most serious alert that is in effect or on its way.
    func alert(at date: Date) -> Alert? {
        alerts?.first { ($0.ends ?? .distantFuture) > date }
    }

    static func load(for place: WidgetPlace, from defaults: UserDefaults? = UserDefaults(suiteName: WidgetPlace.appGroup)) -> WidgetForecast? {
        let saved = defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetForecast.self, from: $0) }
        return saved?.locationKey == place.locationKey ? saved : nil
    }

    func save(to defaults: UserDefaults? = UserDefaults(suiteName: WidgetPlace.appGroup)) {
        defaults?.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}
