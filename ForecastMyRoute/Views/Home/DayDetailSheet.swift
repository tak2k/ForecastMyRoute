import SwiftUI

/// One day of the forecast, hour by hour.
struct DayDetailSheet: View {
    let day: DailyConditions
    let placeName: String
    let coordinate: Coordinate
    let timeZone: TimeZone
    var service: any LocalWeatherProviding = WeatherKitService()

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var hours: [HourlyConditions] = []
    @State private var errorMessage: String?
    @State private var attempt = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    summaryCard
                    hoursCard
                    AppleWeatherAttributionView()
                        .padding(.horizontal, 4)
                }
                .padding(14)
            }
            .background(BSColor.tertiaryBackground)
            .navigationTitle(settings.formatLongDay(day.date, in: timeZone))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task(id: attempt) { await load() }
    }

    private func load() async {
        errorMessage = nil
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = calendar.startOfDay(for: day.date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        do {
            hours = try await service.fetchHours(at: coordinate, from: start, to: end)
            if hours.isEmpty { errorMessage = "There's no hourly forecast for this day yet." }
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    private var summaryCard: some View {
        BSCard(headerTitle: placeName, headerIcon: "calendar") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ConditionIcon(condition: day.condition, isDay: true)
                    Text(day.condition.title)
                        .font(.headline)
                    Spacer(minLength: 8)
                    Text("\(settings.formatTemperature(day.highCelsius)) / \(settings.formatTemperature(day.lowCelsius))")
                        .font(.headline)
                        .accessibilityLabel("High \(settings.formatTemperature(day.highCelsius)), low \(settings.formatTemperature(day.lowCelsius))")
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    WeatherDetail(title: "Rain or Snow", value: "\(day.precipitationProbability)%", icon: "umbrella.fill")
                    if !hours.isEmpty {
                        let total = hours.map(\.precipitationMM).reduce(0, +)
                        WeatherDetail(title: "Amount", value: settings.formatPrecipitation(mm: total), icon: "drop.fill")
                        WeatherDetail(
                            title: "Top Wind",
                            value: settings.formatWindSpeed(kmh: hours.map(\.windSpeedKmh).max() ?? 0),
                            icon: "wind"
                        )
                        WeatherDetail(
                            title: "Top Gust",
                            value: settings.formatWindSpeed(kmh: hours.map(\.windGustsKmh).max() ?? 0),
                            icon: "wind"
                        )
                    }
                    if let uvIndex = day.uvIndex {
                        WeatherDetail(title: "UV Index", value: "\(uvIndex)", icon: "sun.max.fill")
                    }
                    if let sunrise = day.sunrise {
                        WeatherDetail(title: "Sunrise", value: settings.formatTime(sunrise, in: timeZone), icon: "sunrise.fill")
                    }
                    if let sunset = day.sunset {
                        WeatherDetail(title: "Sunset", value: settings.formatTime(sunset, in: timeZone), icon: "sunset.fill")
                    }
                }
            }
            .foregroundStyle(BSColor.bodyText)
            .padding(14)
        }
    }

    private var hoursCard: some View {
        BSCard(headerTitle: "Hour by Hour", headerIcon: "clock.fill") {
            if let errorMessage {
                VStack(alignment: .leading, spacing: 10) {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(BSColor.bodyText)
                    Button("Try Again") { attempt += 1 }
                        .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            } else if hours.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(30)
            } else {
                VStack(spacing: 0) {
                    ForEach(hours, id: \.date) { hour in
                        HStack(spacing: 10) {
                            Text(settings.formatHour(hour.date, in: timeZone))
                                .foregroundStyle(BSColor.mutedText)
                                .frame(width: 58, alignment: .leading)
                            ConditionIcon(condition: hour.condition, isDay: hour.isDay)
                                .frame(width: 34)
                            RainChance(percent: hour.precipitationProbability)
                                .frame(width: 42, alignment: .leading)
                            Spacer(minLength: 0)
                            Label(settings.formatWindSpeed(kmh: hour.windSpeedKmh), systemImage: "wind")
                                .font(.caption)
                                .foregroundStyle(BSColor.mutedText)
                            Text(settings.formatTemperature(hour.temperatureCelsius))
                                .fontWeight(.semibold)
                                .foregroundStyle(BSColor.bodyText)
                                .frame(width: 46, alignment: .trailing)
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .combine)
                        if hour != hours.last {
                            Divider().overlay(BSColor.border)
                        }
                    }
                }
            }
        }
    }
}

struct WeatherDetail: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(BSColor.primary)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(BSColor.mutedText)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BSColor.bodyText)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
