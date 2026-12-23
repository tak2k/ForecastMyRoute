import SwiftUI

/// The everyday forecast itself, drawn only from the values passed in.
struct HomeWeatherContent: View {
    let weather: LocalWeather
    let placeName: String
    let coordinate: Coordinate
    /// Nil when the current location is showing.
    let driveDestination: RouteLocation?
    let onPlanDrive: (RouteLocation?) -> Void

    @Environment(AppSettings.self) private var settings
    @State private var showAlerts = false

    var body: some View {
        VStack(spacing: 14) {
            alertBanner
            currentCard
            hourlyCard
            if RadarSource.covers(coordinate) {
                RadarCard(center: coordinate, placeName: placeName)
            }
            planDriveCard
            dailyCard
            detailsCard
            AppleWeatherAttributionView()
                .padding(.horizontal, 4)
        }
        .sheet(isPresented: $showAlerts) {
            RouteAlertsSheet(alerts: weather.alerts)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Alerts

    @ViewBuilder
    private var alertBanner: some View {
        if let first = weather.alerts.first {
            Button {
                showAlerts = true
            } label: {
                BSAlertBanner(
                    variant: first.severity.bsVariant,
                    title: weather.alerts.count == 1
                        ? first.event
                        : "\(first.event) and \(weather.alerts.count - 1) more",
                    message: first.headline,
                    trailingChevron: true
                )
            }
            .buttonStyle(.plain)
        } else if weather.alertCheckFailed {
            BSAlertBanner(
                variant: .warning,
                title: "Weather alerts couldn't be checked",
                message: "Pull down to try again."
            )
        }
    }

    // MARK: - Now

    private var currentCard: some View {
        let current = weather.current

        return VStack(spacing: 6) {
            Text(placeName)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)

            HStack(spacing: 14) {
                Image(systemName: current.condition.sfSymbol(isDay: current.isDay))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 46))
                    .accessibilityHidden(true)
                Text(settings.formatTemperature(current.temperatureCelsius))
                    .font(.system(size: 72, weight: .light))
            }

            Text(current.condition.title)
                .font(.headline)

            HStack(spacing: 12) {
                if let today = weather.daily.first {
                    Text("High \(settings.formatTemperature(today.highCelsius))")
                    Text("Low \(settings.formatTemperature(today.lowCelsius))")
                }
                Text("Feels like \(settings.formatTemperature(current.apparentTemperatureCelsius))")
            }
            .font(.subheadline)

            Text("Updated \(settings.formatTime(weather.fetchedAt))")
                .font(.caption)
                .opacity(0.8)
                .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .background(
            LinearGradient(colors: skyColors, startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: BSRadius.lg, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    private var skyColors: [Color] {
        if !weather.current.isDay {
            return [Color(red: 0.06, green: 0.09, blue: 0.16), Color(red: 0.19, green: 0.18, blue: 0.45)]
        }
        switch weather.current.condition {
        case .clearSky, .mainlyClear, .partlyCloudy:
            return [Color(red: 0.11, green: 0.31, blue: 0.78), Color(red: 0.01, green: 0.41, blue: 0.63)]
        default:
            return [Color(red: 0.20, green: 0.25, blue: 0.33), Color(red: 0.28, green: 0.38, blue: 0.50)]
        }
    }

    // MARK: - Hourly

    private var hourlyCard: some View {
        BSCard(headerTitle: "Next 24 Hours", headerIcon: "clock.fill") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(Array(weather.hourly.enumerated()), id: \.element.date) { index, hour in
                        // The hour's forecast can differ from what it's doing now, which the card above shows.
                        let isNow = index == 0
                        VStack(spacing: 7) {
                            Text(isNow ? "Now" : settings.formatHour(hour.date, in: weather.timeZone))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BSColor.mutedText)
                            conditionIcon(
                                isNow ? weather.current.condition : hour.condition,
                                isDay: isNow ? weather.current.isDay : hour.isDay
                            )
                            rainChance(hour.precipitationProbability)
                            Text(settings.formatTemperature(
                                isNow ? weather.current.temperatureCelsius : hour.temperatureCelsius
                            ))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BSColor.bodyText)
                        }
                        .fixedSize()
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(14)
            }
        }
    }

    // MARK: - Daily

    private var dailyCard: some View {
        BSCard(headerTitle: "\(weather.daily.count)-Day Forecast", headerIcon: "calendar") {
            VStack(spacing: 0) {
                ForEach(Array(weather.daily.enumerated()), id: \.element.date) { index, day in
                    if index > 0 {
                        Divider().overlay(BSColor.border)
                    }
                    HStack(spacing: 8) {
                        Text(index == 0 ? "Today" : settings.formatWeekday(day.date, in: weather.timeZone))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(BSColor.bodyText)
                            .frame(width: 52, alignment: .leading)

                        VStack(spacing: 2) {
                            conditionIcon(day.condition, isDay: true)
                            if day.precipitationProbability >= 10 {
                                rainChance(day.precipitationProbability)
                            }
                        }
                        .frame(width: 42, height: 44)

                        Text(settings.formatTemperature(day.lowCelsius))
                            .foregroundStyle(BSColor.mutedText)
                            .frame(width: 44, alignment: .trailing)

                        temperatureBar(day.temperatureSpan(within: weather.daily))

                        Text(settings.formatTemperature(day.highCelsius))
                            .fontWeight(.semibold)
                            .foregroundStyle(BSColor.bodyText)
                            .frame(width: 44, alignment: .leading)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(day.condition.title)
                }
            }
        }
    }

    private func temperatureBar(_ span: ClosedRange<Double>) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(BSColor.secondaryBackground)
                Capsule()
                    .fill(LinearGradient(
                        colors: [BSColor.info, BSColor.warning],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .frame(width: max(6, geometry.size.width * (span.upperBound - span.lowerBound)))
                    .offset(x: min(geometry.size.width - 6, geometry.size.width * span.lowerBound))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }

    // MARK: - Plan a drive

    private var planDriveCard: some View {
        BSCard(headerTitle: "Going Somewhere?", headerIcon: "road.lanes") {
            VStack(alignment: .leading, spacing: 12) {
                Text("See the weather along your drive, with gas, food and hotels on the way.")
                    .font(.subheadline)
                    .foregroundStyle(BSColor.mutedText)
                Button {
                    onPlanDrive(driveDestination)
                } label: {
                    Label(
                        driveDestination.map { "Plan a Drive to \($0.displayTitle)" } ?? "Plan a Drive",
                        systemImage: "map.fill"
                    )
                    .lineLimit(1)
                }
                .buttonStyle(BSButtonStyle(variant: .primary, size: .md, fullWidth: true))
            }
            .padding(14)
        }
    }

    // MARK: - Details

    private var detailsCard: some View {
        let current = weather.current

        return BSCard(headerTitle: "Details", headerIcon: "list.bullet") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                detail("Wind", settings.formatWindSpeed(kmh: current.windSpeedKmh), "wind")
                detail("Gusts", settings.formatWindSpeed(kmh: current.windGustsKmh), "wind")
                detail("Humidity", "\(Int((current.humidity * 100).rounded()))%", "humidity.fill")
                detail("Dew Point", settings.formatTemperature(current.dewPointCelsius), "drop.fill")
                detail("UV Index", "\(current.uvIndex)", "sun.max.fill")
                detail("Visibility", settings.formatDistance(current.visibilityMeters), "eye.fill")
                if let sunrise = weather.daily.first?.sunrise {
                    detail("Sunrise", settings.formatTime(sunrise, in: weather.timeZone), "sunrise.fill")
                }
                if let sunset = weather.daily.first?.sunset {
                    detail("Sunset", settings.formatTime(sunset, in: weather.timeZone), "sunset.fill")
                }
                detail("Pressure", settings.formatPressure(hPa: current.pressureHPa), "gauge.medium")
            }
            .padding(14)
        }
    }

    private func detail(_ title: String, _ value: String, _ icon: String) -> some View {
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

    // MARK: - Shared pieces

    private func conditionIcon(_ condition: WeatherCondition, isDay: Bool) -> some View {
        let isPartlyCloudy = condition == .partlyCloudy
        let isSunny = isDay && !isPartlyCloudy && condition.baseSeverity == .clear
        let mainColor = isSunny ? BSColor.warning : BSColor.secondary

        // The second color is for the sun behind the cloud.
        return Image(systemName: condition.sfSymbol(isDay: isDay))
            .font(.title3)
            .symbolRenderingMode(.palette)
            .foregroundStyle(mainColor, isPartlyCloudy && isDay ? BSColor.warning : mainColor)
            .frame(height: 24)
            .accessibilityLabel(condition.title)
    }

    private func rainChance(_ percent: Int) -> some View {
        Text("\(percent)%")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(BSColor.info)
            .opacity(percent >= 10 ? 1 : 0)
            .accessibilityLabel("\(percent)% chance of rain or snow")
            .accessibilityHidden(percent < 10)
    }
}
