import Foundation

struct CurrentConditions: Hashable, Sendable {
    let temperatureCelsius: Double
    let apparentTemperatureCelsius: Double
    let dewPointCelsius: Double
    /// 0...1
    let humidity: Double
    let pressureHPa: Double
    let uvIndex: Int
    let windSpeedKmh: Double
    let windGustsKmh: Double
    let visibilityMeters: Double
    let condition: WeatherCondition
    let isDay: Bool
}

struct DailyConditions: Hashable, Identifiable, Sendable {
    var id: Date { date }
    let date: Date
    let condition: WeatherCondition
    let lowCelsius: Double
    let highCelsius: Double
    let precipitationProbability: Int
    let sunrise: Date?
    let sunset: Date?
    var uvIndex: Int?

    /// Where this day's low and high fall between the coldest and warmest of the period, from 0 to 1.
    func temperatureSpan(within days: [DailyConditions]) -> ClosedRange<Double> {
        let coldest = days.map(\.lowCelsius).min() ?? lowCelsius
        let warmest = days.map(\.highCelsius).max() ?? highCelsius
        guard warmest > coldest else { return 0...1 }
        let start = min(1, max(0, (lowCelsius - coldest) / (warmest - coldest)))
        let end = min(1, max(start, (highCelsius - coldest) / (warmest - coldest)))
        return start...end
    }
}

/// The everyday forecast for one place.
struct LocalWeather: Hashable, Sendable {
    let current: CurrentConditions
    let hourly: [HourlyConditions]
    let daily: [DailyConditions]
    let alerts: [WeatherAlert]
    let alertCheckFailed: Bool
    /// The place's own time zone, so sunrise in another city isn't shown in the phone's time.
    let timeZone: TimeZone
    let fetchedAt: Date
    /// Minute by minute, and empty where Apple doesn't offer it.
    var nextHour: [MinutePrecipitation] = []
}

extension Coordinate {
    /// Same value for spots about a kilometer apart, so small GPS changes don't reload the forecast.
    var weatherKey: String {
        String(format: "%.2f,%.2f", latitude, longitude)
    }
}
