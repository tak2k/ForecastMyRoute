import CoreLocation
import SwiftUI
import WeatherKit
import WidgetKit

@main
struct SkylineWidgets: WidgetBundle {
    var body: some Widget {
        WeatherWidget()
        DailyWidget()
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

struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SkylineDaily", provider: WeatherTimeline()) { entry in
            WeatherWidgetView(entry: entry, showsDays: true)
        }
        .configurationDisplayName("5-Day Forecast")
        .description("The next five days for the place you last looked at in the app.")
        .supportedFamilies([.systemMedium])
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
        let now = Date()
        let hour = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 3600).rounded(.down) * 3600)
        let today = Calendar.current.startOfDay(for: now)

        let hours: [WidgetForecast.Hour] = (0..<8).map { (index: Int) -> WidgetForecast.Hour in
            WidgetForecast.Hour(
                date: hour.addingTimeInterval(Double(index) * 3600),
                celsius: 24 - Double(index),
                symbol: index < 3 ? "cloud.sun" : "cloud.rain",
                condition: "Partly Cloudy",
                rainChance: index * 10
            )
        }
        let days: [WidgetForecast.Day] = (0..<5).map { (index: Int) -> WidgetForecast.Day in
            let isRainy = index == 2
            return WidgetForecast.Day(
                date: today.addingTimeInterval(Double(index) * 86_400),
                lowCelsius: 17 - Double(index),
                highCelsius: 26 - Double(index),
                symbol: isRainy ? "cloud.rain" : "sun.max",
                rainChance: isRainy ? 60 : 0
            )
        }
        let place = WidgetPlace(
            name: "Orlando, FL",
            latitude: 28.54,
            longitude: -81.38,
            timeZoneIdentifier: TimeZone.current.identifier,
            usesFahrenheit: Locale.current.measurementSystem != .metric
        )
        let forecast = WidgetForecast(locationKey: "", fetchedAt: now, hours: hours, days: days, alerts: [])
        return WeatherEntry(date: now, place: place, forecast: forecast)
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
            // A failed alert check is worth repeating sooner too.
            let isWorking = entries.first?.problem == nil && entries.first?.forecast?.alerts != nil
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
           var fresh = try? await download(for: place) {
            // A failed check doesn't mean a known alert is over. It still disappears when it ends.
            fresh.alerts = fresh.alerts ?? forecast?.alerts
            fresh.save()
            forecast = fresh
        }
        guard let forecast, forecast.hour(at: now) != nil else {
            return [WeatherEntry(date: now, place: place, problem: .noForecast)]
        }

        // Continues for as long as the forecast does, in case the next refresh comes late.
        let hours = forecast.hours(after: now, count: 12).map(\.date)
        // An alert should disappear when it ends, not at the next full hour.
        let alertEnds = (forecast.alerts ?? []).compactMap(\.ends).filter { $0 > now && $0 < (hours.last ?? now) }
        return ([now] + Set(hours + alertEnds).sorted()).map {
            WeatherEntry(date: $0, place: place, forecast: forecast)
        }
    }

    private func download(for place: WidgetPlace) async throws -> WidgetForecast {
        let now = Date()
        async let alerts = WidgetAlertSource.fetch(latitude: place.latitude, longitude: place.longitude)
        let (hourly, daily) = try await WeatherService.shared.weather(
            for: CLLocation(latitude: place.latitude, longitude: place.longitude),
            including: .hourly, .daily
        )
        let recent = hourly.forecast.filter { $0.date > now.addingTimeInterval(-3600) }.prefix(24)
        let hours: [WidgetForecast.Hour] = recent.map { hour -> WidgetForecast.Hour in
            WidgetForecast.Hour(
                date: hour.date,
                celsius: hour.temperature.converted(to: .celsius).value,
                symbol: hour.symbolName,
                condition: hour.condition.description,
                rainChance: Int((hour.precipitationChance * 100).rounded())
            )
        }
        let days: [WidgetForecast.Day] = daily.forecast.prefix(7).map { day -> WidgetForecast.Day in
            WidgetForecast.Day(
                date: day.date,
                lowCelsius: day.lowTemperature.converted(to: .celsius).value,
                highCelsius: day.highTemperature.converted(to: .celsius).value,
                symbol: day.symbolName,
                rainChance: Int((day.precipitationChance * 100).rounded())
            )
        }
        return WidgetForecast(
            locationKey: place.locationKey,
            fetchedAt: now,
            hours: hours,
            days: days,
            alerts: await alerts
        )
    }
}

struct WeatherWidgetView: View {
    let entry: WeatherEntry
    var showsDays = false

    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let place = entry.place, let forecast = entry.forecast, let now = forecast.hour(at: entry.date) {
                switch family {
                case .accessoryCircular: circular(place, now)
                case .accessoryRectangular: rectangular(place, forecast, now)
                case .accessoryInline:
                    Label("\(degrees(now.celsius, place)) \(now.condition)", systemImage: now.symbol)
                case .systemMedium:
                    if showsDays {
                        fiveDays(place, forecast, now)
                    } else {
                        medium(place, forecast, now)
                    }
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

    private func small(
        _ place: WidgetPlace,
        _ forecast: WidgetForecast,
        _ now: WidgetForecast.Hour,
        messageIsBeside: Bool = false
    ) -> some View {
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
            if !messageIsBeside, let alert = forecast.alert(at: entry.date) {
                alertLabel(alert)
            } else if now.rainChance >= 10 {
                Label("\(now.rainChance)%", systemImage: "umbrella.fill")
                    .font(.caption.weight(.semibold))
                    .accessibilityLabel("\(now.rainChance)% chance of rain or snow")
            } else if !messageIsBeside {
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
            small(place, forecast, now, messageIsBeside: true)
                .frame(maxWidth: 125)
            VStack(spacing: 8) {
                Group {
                    if let alert = forecast.alert(at: entry.date) {
                        alertLabel(alert)
                    } else {
                        message(place, now)
                    }
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                Spacer(minLength: 0)
                hourColumns(hours, showsRain: showsRain, place)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(.white)
    }

    private func fiveDays(_ place: WidgetPlace, _ forecast: WidgetForecast, _ now: WidgetForecast.Hour) -> some View {
        let days = forecast.days(from: entry.date, count: 5)
        let showsRain = days.contains { $0.rainChance >= 10 }

        return HStack(spacing: 14) {
            small(place, forecast, now)
                .frame(maxWidth: 125)
            VStack(spacing: 0) {
                ForEach(days, id: \.date) { day in
                    HStack(spacing: 4) {
                        Text(day == days.first ? "Today" : weekday(day.date, place))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        icon(day.symbol)
                            .frame(width: 24)
                        if showsRain {
                            Text(day.rainChance >= 10 ? "\(day.rainChance)%" : "")
                                .font(.caption2)
                                .frame(width: 32)
                        }
                        Text(degrees(day.lowCelsius, place))
                            .opacity(0.75)
                            .frame(width: 34, alignment: .trailing)
                            .accessibilityLabel("Low \(degrees(day.lowCelsius, place))")
                        Text(degrees(day.highCelsius, place))
                            .fontWeight(.semibold)
                            .frame(width: 34, alignment: .trailing)
                            .accessibilityLabel("High \(degrees(day.highCelsius, place))")
                    }
                    .font(.footnote)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxHeight: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .foregroundStyle(.white)
    }

    /// Takes the place of the message, because a cheerful line doesn't belong beside a warning.
    private func alertLabel(_ alert: WidgetForecast.Alert) -> some View {
        (Text(Image(systemName: "exclamationmark.triangle.fill")).foregroundColor(.yellow) + Text(" \(alert.name)"))
            .font(.caption.weight(.bold))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .accessibilityLabel("Weather alert: \(alert.name)")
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
            if let alert = forecast.alert(at: entry.date) {
                Label(alert.name, systemImage: "exclamationmark.triangle.fill")
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else if let day = forecast.day(at: entry.date) {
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

    private func weekday(_ date: Date, _ place: WidgetPlace) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = place.timeZone
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter.string(from: date)
    }

    private func hourLabel(_ date: Date, _ place: WidgetPlace) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = place.timeZone
        formatter.setLocalizedDateFormatFromTemplate("j")
        return formatter.string(from: date)
    }
}
