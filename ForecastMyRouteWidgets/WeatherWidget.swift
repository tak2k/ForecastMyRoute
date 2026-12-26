import CoreLocation
import SwiftUI
import WeatherKit
import WidgetKit

@main
struct SkylineWidgets: WidgetBundle {
    var body: some Widget {
        WeatherWidget()
    }
}

struct WeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SkylineWeather", provider: WeatherTimeline()) { entry in
            WeatherWidgetView(entry: entry)
        }
        .configurationDisplayName("Weather")
        .description("The weather for the place you last looked at in the app.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WeatherEntry: TimelineEntry {
    enum Problem {
        case noPlace
        case noForecast
    }

    let date: Date
    var place: WidgetPlace?
    var forecast: WidgetForecast?
    var problem: Problem?

    static var sample: WeatherEntry {
        let hour = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 3600).rounded(.down) * 3600)
        return WeatherEntry(
            date: Date(),
            place: WidgetPlace(
                name: "Orlando, FL",
                latitude: 28.54,
                longitude: -81.38,
                timeZoneIdentifier: TimeZone.current.identifier,
                usesFahrenheit: Locale.current.measurementSystem != .metric
            ),
            forecast: WidgetForecast(
                locationKey: "",
                fetchedAt: Date(),
                hours: (0..<8).map {
                    WidgetForecast.Hour(
                        date: hour.addingTimeInterval(Double($0) * 3600),
                        celsius: 24 - Double($0),
                        symbol: $0 < 3 ? "cloud.sun" : "cloud.rain",
                        condition: "Partly Cloudy",
                        rainChance: $0 * 10
                    )
                },
                days: [WidgetForecast.Day(date: .distantPast, lowCelsius: 17, highCelsius: 26)]
            )
        )
    }
}

struct WeatherTimeline: TimelineProvider {
    /// Each refresh is a WeatherKit request, and hourly entries fill the time between them.
    private static let refreshInterval: TimeInterval = 2 * 3600

    func placeholder(in context: Context) -> WeatherEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (WeatherEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
            return
        }
        Task { completion(await entries().first ?? .sample) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeatherEntry>) -> Void) {
        Task {
            let entries = await entries()
            let isWorking = entries.first?.problem == nil
            let next = Date().addingTimeInterval(isWorking ? Self.refreshInterval : 30 * 60)
            completion(Timeline(entries: entries, policy: .after(next)))
        }
    }

    private func entries() async -> [WeatherEntry] {
        let now = Date()
        guard let place = WidgetPlace.load() else {
            return [WeatherEntry(date: now, problem: .noPlace)]
        }

        var forecast = WidgetForecast.load(for: place)
        // Several widgets can refresh together, and one download is enough for all of them.
        if forecast.map({ now.timeIntervalSince($0.fetchedAt) > 20 * 60 }) ?? true,
           let fresh = try? await download(for: place) {
            fresh.save()
            forecast = fresh
        }
        guard let forecast, forecast.hour(at: now) != nil else {
            return [WeatherEntry(date: now, place: place, problem: .noForecast)]
        }

        // Continues for as long as the forecast does, in case the next refresh comes late.
        let later = forecast.hours(after: now, count: 12).map {
            WeatherEntry(date: $0.date, place: place, forecast: forecast)
        }
        return [WeatherEntry(date: now, place: place, forecast: forecast)] + later
    }

    private func download(for place: WidgetPlace) async throws -> WidgetForecast {
        let now = Date()
        let (hourly, daily) = try await WeatherService.shared.weather(
            for: CLLocation(latitude: place.latitude, longitude: place.longitude),
            including: .hourly, .daily
        )
        return WidgetForecast(
            locationKey: place.locationKey,
            fetchedAt: now,
            hours: hourly.forecast.filter { $0.date > now.addingTimeInterval(-3600) }.prefix(24).map {
                WidgetForecast.Hour(
                    date: $0.date,
                    celsius: $0.temperature.converted(to: .celsius).value,
                    symbol: $0.symbolName,
                    condition: $0.condition.description,
                    rainChance: Int(($0.precipitationChance * 100).rounded())
                )
            },
            days: daily.forecast.prefix(3).map {
                WidgetForecast.Day(
                    date: $0.date,
                    lowCelsius: $0.lowTemperature.converted(to: .celsius).value,
                    highCelsius: $0.highTemperature.converted(to: .celsius).value
                )
            }
        )
    }
}

struct WeatherWidgetView: View {
    let entry: WeatherEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let place = entry.place, let forecast = entry.forecast, let now = forecast.hour(at: entry.date) {
                switch family {
                case .accessoryCircular: circular(place, now)
                case .accessoryRectangular: rectangular(place, forecast, now)
                case .accessoryInline:
                    Label("\(degrees(now.celsius, place)) \(now.condition)", systemImage: now.symbol)
                case .systemMedium: medium(place, forecast, now)
                default: small(place, forecast, now)
                }
            } else {
                problem
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [Color(red: 0.11, green: 0.31, blue: 0.70), Color(red: 0.05, green: 0.13, blue: 0.30)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var problem: some View {
        Text(entry.problem == .noPlace ? "Open SkylineForecast to set your place" : "Weather isn't available right now")
            .font(.caption)
            .multilineTextAlignment(.center)
            .foregroundStyle(isOnLockScreen ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
    }

    private var isOnLockScreen: Bool {
        family != .systemSmall && family != .systemMedium
    }

    // MARK: - Home Screen

    private func small(_ place: WidgetPlace, _ forecast: WidgetForecast, _ now: WidgetForecast.Hour) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(place.name)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            HStack {
                Text(degrees(now.celsius, place))
                    .font(.system(size: 40, weight: .light))
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                icon(now.symbol)
                    .font(.title2)
            }
            Spacer(minLength: 0)
            if now.rainChance >= 10 {
                Label("\(now.rainChance)%", systemImage: "umbrella.fill")
                    .font(.caption.weight(.semibold))
                    .accessibilityLabel("\(now.rainChance)% chance of rain or snow")
            } else if family == .systemSmall {
                // The medium widget has room for the message beside this.
                message(place, now)
            } else {
                Text(now.condition)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if let day = forecast.day(at: entry.date) {
                Text("H \(degrees(day.highCelsius, place))  L \(degrees(day.lowCelsius, place))")
                    .font(.caption)
                    .accessibilityLabel("High \(degrees(day.highCelsius, place)), low \(degrees(day.lowCelsius, place))")
            }
            attribution
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func medium(_ place: WidgetPlace, _ forecast: WidgetForecast, _ now: WidgetForecast.Hour) -> some View {
        let hours = forecast.hours(after: entry.date, count: 5)
        let showsRain = hours.contains { $0.rainChance >= 10 }

        return HStack(spacing: 14) {
            small(place, forecast, now)
                .frame(maxWidth: 125)
            VStack(spacing: 8) {
                message(place, now)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
                hourColumns(hours, showsRain: showsRain, place)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(.white)
    }

    private func message(_ place: WidgetPlace, _ now: WidgetForecast.Hour) -> some View {
        Text(CheerfulMessage.text(for: now, at: entry.date, in: place.timeZone))
            .font(.caption.weight(.medium))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
    }

    private func hourColumns(_ hours: [WidgetForecast.Hour], showsRain: Bool, _ place: WidgetPlace) -> some View {
        HStack(spacing: 0) {
            ForEach(hours, id: \.date) { hour in
                VStack(spacing: 6) {
                    Text(hourLabel(hour.date, place))
                        .font(.caption2)
                        .opacity(0.8)
                    icon(hour.symbol)
                        .font(showsRain ? .body : .title3)
                        .frame(height: 22)
                    if showsRain {
                        Text("\(hour.rainChance)%")
                            .font(.caption2)
                            .opacity(hour.rainChance >= 10 ? 1 : 0)
                    }
                    Text(degrees(hour.celsius, place))
                        .font((showsRain ? Font.caption : .subheadline).weight(.semibold))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Apple requires its weather credit wherever the data is shown.
    private var attribution: some View {
        Text("\u{F8FF} Weather")
            .font(.system(size: 9))
            .opacity(0.8)
            .accessibilityLabel("Apple Weather")
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .symbolRenderingMode(.multicolor)
    }

    // MARK: - Lock Screen

    private func circular(_ place: WidgetPlace, _ now: WidgetForecast.Hour) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: now.symbol)
                    .font(.caption)
                Text(degrees(now.celsius, place))
                    .font(.title3.weight(.semibold))
            }
        }
    }

    private func rectangular(_ place: WidgetPlace, _ forecast: WidgetForecast, _ now: WidgetForecast.Hour) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Label("\(degrees(now.celsius, place)) \(now.condition)", systemImage: now.symbol)
                .font(.headline)
                .lineLimit(1)
            if let day = forecast.day(at: entry.date) {
                Text("High \(degrees(day.highCelsius, place)), low \(degrees(day.lowCelsius, place))")
            }
            Text("Rain \(now.rainChance)%  ·  \u{F8FF} Weather")
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Text

    private func degrees(_ celsius: Double, _ place: WidgetPlace) -> String {
        "\(Int((place.usesFahrenheit ? celsius * 9 / 5 + 32 : celsius).rounded()))°"
    }

    private func hourLabel(_ date: Date, _ place: WidgetPlace) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = place.timeZone
        formatter.setLocalizedDateFormatFromTemplate("j")
        return formatter.string(from: date)
    }
}
