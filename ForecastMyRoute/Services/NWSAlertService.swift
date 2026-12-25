import Foundation

/// Alerts found along a route, kept with the checkpoint each one was issued for.
struct RouteAlertLookup: Sendable {
    var alertsByWaypointID: [UUID: [WeatherAlert]] = [:]
    /// True when at least one checkpoint could not be checked, so "no alerts" can't be trusted.
    var checkFailed: Bool = false
}

struct NWSAlertService: Sendable {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// Looks up active and upcoming alerts at every US checkpoint. Results are not filtered by time,
    /// so the same lookup can be reused to compare different departure times.
    func fetchAlerts(for waypoints: [RouteWaypoint]) async -> RouteAlertLookup {
        var lookup = RouteAlertLookup()

        await withTaskGroup(of: (UUID, [WeatherAlert]?).self) { group in
            for waypoint in waypoints where Self.isLikelyUSCoordinate(waypoint.coordinate) {
                group.addTask {
                    (waypoint.id, await fetchAlertsForPoint(waypoint.coordinate))
                }
            }

            for await (waypointID, alerts) in group {
                if let alerts {
                    lookup.alertsByWaypointID[waypointID] = alerts
                } else {
                    lookup.checkFailed = true
                }
            }
        }

        return lookup
    }

    /// Alerts in effect or coming up at one place, most severe first. Returns nil when the check failed.
    /// Places outside the US return an empty array because the National Weather Service doesn't cover them.
    func fetchAlerts(at coordinate: Coordinate) async -> [WeatherAlert]? {
        guard Self.isLikelyUSCoordinate(coordinate) else { return [] }
        let now = Date()
        return await fetchAlertsForPoint(coordinate)?
            .filter { ($0.expires ?? .distantFuture) > now }
            .sorted { $0.severity > $1.severity }
    }

    /// Returns nil when the check failed, and an empty array when there are no alerts.
    private func fetchAlertsForPoint(_ coordinate: Coordinate) async -> [WeatherAlert]? {
        let lat = String(format: "%.4f", coordinate.latitude)
        let lon = String(format: "%.4f", coordinate.longitude)
        guard let url = URL(string: "https://api.weather.gov/alerts/active?point=\(lat),\(lon)") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.setValue("SkylineForecast/1.0 (iOS; weather alerts)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            // NWS answers 400 "out of bounds" for points outside the US, such as in Canada or Mexico.
            if http.statusCode == 400 { return [] }
            guard (200...299).contains(http.statusCode) else { return nil }
            return try Self.parseAlerts(from: data)
        } catch {
            return nil
        }
    }

    static func parseAlerts(from data: Data) throws -> [WeatherAlert] {
        let decoded = try JSONDecoder().decode(NWSFeatureCollection.self, from: data)
        let isoWithFractional = ISO8601DateFormatter()
        isoWithFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoStandard = ISO8601DateFormatter()
        isoStandard.formatOptions = [.withInternetDateTime]

        func parseDate(_ raw: String?) -> Date? {
            guard let raw else { return nil }
            return isoWithFractional.date(from: raw) ?? isoStandard.date(from: raw)
        }

        return decoded.features.compactMap { feature in
            let props = feature.properties
            guard let event = props.event, !event.isEmpty else { return nil }
            let identifier = feature.id ?? props.id ?? UUID().uuidString
            return WeatherAlert(
                id: identifier,
                event: event,
                severity: AlertSeverity(rawNWSValue: props.severity),
                headline: props.headline ?? event,
                descriptionText: props.description ?? "",
                instruction: props.instruction,
                areaDescription: props.areaDesc ?? "Along route",
                // `onset`/`ends` describe the weather itself. `effective`/`expires` only describe
                // the message, which is usually replaced by a newer one before the event is over.
                effective: parseDate(props.onset) ?? parseDate(props.effective),
                expires: parseDate(props.ends) ?? parseDate(props.expires)
            )
        }
    }

    static func isLikelyUSCoordinate(_ coordinate: Coordinate) -> Bool {
        (18.0...72.0).contains(coordinate.latitude) && (-179.5 ... -64.0).contains(coordinate.longitude)
    }
}

private struct NWSFeatureCollection: Decodable {
    let features: [NWSFeature]
}

private struct NWSFeature: Decodable {
    let id: String?
    let properties: NWSProperties
}

private struct NWSProperties: Decodable {
    let id: String?
    let event: String?
    let severity: String?
    let headline: String?
    let description: String?
    let instruction: String?
    let areaDesc: String?
    let effective: String?
    let onset: String?
    let expires: String?
    let ends: String?
}
