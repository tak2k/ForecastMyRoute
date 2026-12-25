import Foundation

/// The part of an hour that both forecasts have.
struct ComparableHour: Hashable, Sendable {
    let date: Date
    let temperatureCelsius: Double
    let precipitationProbability: Int
}

/// Apple's and the National Weather Service's forecasts for the same hours.
struct ForecastComparison: Equatable, Sendable {
    struct Values: Equatable, Sendable {
        let highCelsius: Double
        let lowCelsius: Double
        let rainChance: Int
    }

    struct Row: Equatable, Identifiable, Sendable {
        /// Nil for the next 24 hours.
        let day: Date?
        let apple: Values
        let weatherService: Values

        var id: Date { day ?? .distantPast }

        var temperatureGapCelsius: Double {
            max(abs(apple.highCelsius - weatherService.highCelsius), abs(apple.lowCelsius - weatherService.lowCelsius))
        }

        var rainGap: Int { abs(apple.rainChance - weatherService.rainChance) }

        /// Five degrees Fahrenheit, or 30 points of rain chance, is enough to change plans.
        var differs: Bool { temperatureGapCelsius >= 2.7 || rainGap >= 30 }
    }

    let rows: [Row]

    /// Compares only periods both forecasts cover completely, because a partial day has a different high and low.
    init(apple: LocalWeather, weatherService hours: [ComparableHour], days: Int = 5) {
        var rows: [Row] = []

        let shared = Set(apple.hourly.map(\.date)).intersection(hours.map(\.date))
        let appleNext = apple.hourly
            .filter { shared.contains($0.date) }
            .map { ComparableHour(
                date: $0.date,
                temperatureCelsius: $0.temperatureCelsius,
                precipitationProbability: $0.precipitationProbability
            ) }
        if shared.count >= 18,
           let appleValues = Self.values(appleNext),
           let serviceValues = Self.values(hours.filter { shared.contains($0.date) }) {
            rows.append(Row(day: nil, apple: appleValues, weatherService: serviceValues))
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = apple.timeZone
        let byDay = Dictionary(grouping: hours) { calendar.startOfDay(for: $0.date) }
        for day in apple.daily.dropFirst().prefix(days) {
            let start = calendar.startOfDay(for: day.date)
            // 23, because a day loses an hour when the clocks go forward.
            guard let dayHours = byDay[start], dayHours.count >= 23, let serviceValues = Self.values(dayHours) else { continue }
            rows.append(Row(
                day: start,
                apple: Values(
                    highCelsius: day.highCelsius,
                    lowCelsius: day.lowCelsius,
                    rainChance: day.precipitationProbability
                ),
                weatherService: serviceValues
            ))
        }
        self.rows = rows
    }

    private static func values(_ hours: [ComparableHour]) -> Values? {
        guard let high = hours.map(\.temperatureCelsius).max(),
              let low = hours.map(\.temperatureCelsius).min(),
              let rain = hours.map(\.precipitationProbability).max() else { return nil }
        return Values(highCelsius: high, lowCelsius: low, rainChance: rain)
    }
}
