import SwiftUI

struct AirQualityCard: View {
    let coordinate: Coordinate
    let timeZone: TimeZone

    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = AirQualityStore.shared

    /// AirNow covers the US, so other places don't get a card that would always be empty.
    static func isOffered(at coordinate: Coordinate) -> Bool {
        (17.0...72.0).contains(coordinate.latitude) && (-180.0 ... -64.0).contains(coordinate.longitude)
    }

    var body: some View {
        BSCard(headerTitle: "Air Quality", headerIcon: "aqi.medium") {
            VStack(alignment: .leading, spacing: 10) {
                if let reading = AirQualitySource.nearest(to: coordinate, in: store.readings) {
                    content(reading)
                } else if store.hasLoaded {
                    note("No air quality station is reporting near here right now.")
                } else if store.loadFailed {
                    note("Air quality couldn't be loaded.")
                    Button("Try Again") {
                        Task { await store.load(force: true) }
                    }
                    .buttonStyle(BSButtonStyle(variant: .primary, outlined: true, size: .sm))
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await store.load() }
        }
    }

    @ViewBuilder
    private func content(_ reading: AirQualityReading) -> some View {
        HStack(spacing: 12) {
            Text("\(reading.aqi)")
                .font(.title.weight(.bold))
            VStack(alignment: .leading, spacing: 2) {
                Text(reading.category)
                    .font(.subheadline.weight(.semibold))
                Text("Mainly \(reading.pollutantName)")
                    .font(.caption)
                    .foregroundStyle(BSColor.mutedText)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(BSColor.bodyText)
        .accessibilityElement(children: .combine)

        scale(reading.aqi)

        Text(reading.advice)
            .font(.subheadline)
            .foregroundStyle(BSColor.bodyText)

        Text("\(place(reading)) at \(settings.formatTime(reading.observedAt, in: timeZone)). Early readings that may be corrected later. Source: US EPA AirNow and \(reading.agency).")
            .font(.caption2)
            .foregroundStyle(BSColor.mutedText)
    }

    private func place(_ reading: AirQualityReading) -> String {
        reading.state.isEmpty ? reading.area : "\(reading.area), \(reading.state)"
    }

    /// The EPA's colors, with a marker on today's value. 300 and above sits at the far end.
    private func scale(_ aqi: Int) -> some View {
        GeometryReader { geometry in
            let position = geometry.size.width * min(1, CGFloat(aqi) / 300)
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    Color(red: 0, green: 0.89, blue: 0)
                    Color(red: 1, green: 1, blue: 0)
                    Color(red: 1, green: 0.49, blue: 0)
                    Color(red: 1, green: 0, blue: 0)
                    // 201 to 300 is twice as wide as the others.
                    Color(red: 0.56, green: 0.25, blue: 0.59).frame(width: geometry.size.width / 3)
                }
                .clipShape(Capsule())
                Circle()
                    .fill(.white)
                    .overlay(Circle().stroke(BSColor.dark, lineWidth: 2))
                    .frame(width: 14, height: 14)
                    .offset(x: min(max(0, position - 7), geometry.size.width - 14))
            }
            .frame(height: 14)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(BSColor.mutedText)
    }
}
