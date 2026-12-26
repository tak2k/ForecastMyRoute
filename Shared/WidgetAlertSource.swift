import Foundation

/// National Weather Service alerts, cut down to what a widget shows.
enum WidgetAlertSource {
    private struct Response: Decodable {
        struct Feature: Decodable { let properties: Properties }
        struct Properties: Decodable {
            let event: String?
            let severity: String?
            let expires: String?
            let ends: String?
        }
        let features: [Feature]
    }

    /// Returns nil when the check failed, so that isn't mistaken for there being no alerts.
    static func fetch(latitude: Double, longitude: Double) async -> [WidgetForecast.Alert]? {
        // The Weather Service only covers the US.
        guard (18.0...72.0).contains(latitude), (-179.5 ... -64.0).contains(longitude) else { return [] }
        let place = String(format: "%.4f,%.4f", latitude, longitude)
        guard let url = URL(string: "https://api.weather.gov/alerts/active?point=\(place)") else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.setValue("SkylineForecast/1.0 (iOS; weather alerts)", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else { return nil }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return try? parse(data)
        case 400: return []
        default: return nil
        }
    }

    /// The most severe first.
    static func parse(_ data: Data) throws -> [WidgetForecast.Alert] {
        let formatter = ISO8601DateFormatter()
        let ranks = ["minor": 1, "moderate": 2, "severe": 3, "extreme": 4]
        return try JSONDecoder().decode(Response.self, from: data).features
            .compactMap { feature -> WidgetForecast.Alert? in
                guard let event = feature.properties.event, !event.isEmpty else { return nil }
                return WidgetForecast.Alert(
                    name: event,
                    rank: ranks[feature.properties.severity?.lowercased() ?? ""] ?? 0,
                    // `expires` is only when the message is due to be replaced.
                    ends: (feature.properties.ends ?? feature.properties.expires).flatMap(formatter.date(from:))
                )
            }
            .sorted { $0.rank > $1.rank }
    }
}
