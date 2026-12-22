import Foundation

struct NWSAlertService: Sendable {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchAlerts(
        for waypoints: [RouteWaypoint],
        driveStart: Date,
        driveEnd: Date
    ) async -> [WeatherAlert] {
        let usWaypoints = waypoints.filter { isLikelyUSCoordinate($0.coordinate) }
        guard !usWaypoints.isEmpty else { return [] }

        let sampled = selectRepresentativeWaypoints(from: usWaypoints, maxCount: 4)
        let windowEnd = driveEnd.addingTimeInterval(3600)

        var seenIDs = Set<String>()
        var combined: [WeatherAlert] = []

        await withTaskGroup(of: [WeatherAlert].self) { group in
            for waypoint in sampled {
                group.addTask {
                    await fetchAlertsForPoint(waypoint.coordinate)
                }
            }

            for await batch in group {
                for alert in batch where alert.overlaps(start: driveStart, end: windowEnd) {
                    if seenIDs.insert(alert.id).inserted {
                        combined.append(alert)
                    }
                }
            }
        }

        return combined.sorted { $0.severity > $1.severity }
    }

    private func fetchAlertsForPoint(_ coordinate: Coordinate) async -> [WeatherAlert] {
        let lat = String(format: "%.4f", coordinate.latitude)
        let lon = String(format: "%.4f", coordinate.longitude)
        guard let url = URL(string: "https://api.weather.gov/alerts/active?point=\(lat),\(lon)") else {
            return []
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.setValue("ForecastMyRoute/1.0 (iOS; route weather safety)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return []
            }
            return try Self.parseAlerts(from: data)
        } catch {
            return []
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
                effective: parseDate(props.effective ?? props.onset),
                expires: parseDate(props.expires ?? props.ends)
            )
        }
    }

    private func isLikelyUSCoordinate(_ coordinate: Coordinate) -> Bool {
        (18.0...72.0).contains(coordinate.latitude) && (-179.5 ... -64.0).contains(coordinate.longitude)
    }

    private func selectRepresentativeWaypoints(from waypoints: [RouteWaypoint], maxCount: Int) -> [RouteWaypoint] {
        guard waypoints.count > maxCount else { return waypoints }
        var selected: [RouteWaypoint] = []
        for idx in 0..<maxCount {
            let position = Int(round(Double(idx) * Double(waypoints.count - 1) / Double(maxCount - 1)))
            selected.append(waypoints[position])
        }
        return selected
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
