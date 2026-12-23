import SwiftUI
import WeatherKit

/// The Apple Weather mark and data source link Apple requires wherever its weather is shown.
struct AppleWeatherAttributionView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var attribution: WeatherAttribution?

    private static let fallbackLegalURL = URL(string: "https://weatherkit.apple.com/legal-attribution.html")!

    var body: some View {
        HStack(spacing: 8) {
            AsyncImage(
                url: colorScheme == .dark ? attribution?.combinedMarkDarkURL : attribution?.combinedMarkLightURL
            ) { image in
                image
                    .resizable()
                    .scaledToFit()
            } placeholder: {
                Text("\u{F8FF} Weather")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(BSColor.bodyText)
            }
            .frame(height: 12)
            .accessibilityLabel("Apple Weather")

            Spacer(minLength: 0)

            Link("Data sources", destination: attribution?.legalPageURL ?? Self.fallbackLegalURL)
                .font(.caption2)
                .foregroundStyle(BSColor.mutedText)
                .underline()
        }
        .task {
            attribution = try? await WeatherService.shared.attribution
        }
    }
}
