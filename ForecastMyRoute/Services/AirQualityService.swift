import Foundation
import Observation

/// The latest Air Quality Index for one US reporting area.
struct AirQualityReading: Hashable, Sendable {
    let area: String
    let state: String
    let coordinate: Coordinate
    let aqi: Int
    /// The EPA's own wording, such as "Moderate".
    let category: String
    let pollutant: String
    let agency: String
    let observedAt: Date

    var pollutantName: String {
        switch pollutant {
        case "PM2.5": return "Fine particles (PM2.5)"
        case "PM10": return "Coarse particles (PM10)"
        case "OZONE": return "Ozone"
        case "NO2": return "Nitrogen dioxide"
        case "CO": return "Carbon monoxide"
        default: return pollutant
        }
    }

    var advice: String {
        switch aqi {
        case ...50: return "Air quality is good for being outdoors."
        case ...100: return "Fine for most people. If you're unusually sensitive to pollution, take it easier outdoors."
        case ...150: return "Children, older adults and people with heart or lung conditions should cut back on long or hard activity outdoors."
        case ...200: return "Everyone should cut back on long or hard activity outdoors."
        case ...300: return "Everyone should avoid long or hard activity outdoors."
        default: return "Everyone should avoid activity outdoors."
        }
    }
}

/// Reads the file AirNow, the US EPA's air quality program, updates through every hour.
enum AirQualitySource {
    static let url = URL(string: "https://s3-us-west-1.amazonaws.com/files.airnowtech.org/airnow/today/reportingarea.dat")!
    /// Air can be very different further away than this.
    static let nearbyMeters = 80_000.0
    private static let longestAge: TimeInterval = 4 * 3600

    private static let hoursFromUTC = [
        "EST": -5, "EDT": -4, "CST": -6, "CDT": -5, "MST": -7, "MDT": -6, "PST": -8, "PDT": -7,
        "AKST": -9, "AKDT": -8, "AKT": -9, "HST": -10, "AST": -4
    ]

    /// Keeps each area's current overall reading and skips forecasts and single pollutants.
    static func parse(_ text: String) -> [AirQualityReading] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MM/dd/yy H:mm"

        return text.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard fields.count >= 17, fields[5] == "O", fields[6] == "Y",
                  let latitude = Double(fields[9]), let longitude = Double(fields[10]),
                  let aqi = Int(fields[12]), aqi >= 0,
                  let offset = hoursFromUTC[fields[3]] else { return nil }
            formatter.timeZone = TimeZone(secondsFromGMT: offset * 3600)
            guard let observedAt = formatter.date(from: "\(fields[1]) \(fields[2])") else { return nil }
            return AirQualityReading(
                area: fields[7],
                state: fields[8].trimmingCharacters(in: .whitespaces),
                coordinate: Coordinate(latitude: latitude, longitude: longitude),
                aqi: aqi,
                category: fields[13],
                pollutant: fields[11],
                agency: fields[16],
                observedAt: observedAt
            )
        }
    }

    static func nearest(to coordinate: Coordinate, in readings: [AirQualityReading], now: Date = Date()) -> AirQualityReading? {
        readings
            .filter { now.timeIntervalSince($0.observedAt) < longestAge }
            .map { ($0, RouteSamplingEngine.haversineDistanceMeters(from: coordinate, to: $0.coordinate)) }
            .filter { $0.1 <= nearbyMeters }
            .min { $0.1 < $1.1 }?.0
    }
}

@MainActor
@Observable
final class AirQualityStore {
    /// Shared, because one file covers the whole country.
    static let shared = AirQualityStore()

    private(set) var readings: [AirQualityReading] = []
    private(set) var loadFailed = false
    private var loadedAt = Date.distantPast
    private var isLoading = false

    var hasLoaded: Bool { !readings.isEmpty }

    func load(force: Bool = false) async {
        guard !isLoading, force || Date().timeIntervalSince(loadedAt) > 30 * 60 else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            var request = URLRequest(url: AirQualitySource.url)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let parsed = await Task.detached {
                AirQualitySource.parse(String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? "")
            }.value
            guard !parsed.isEmpty else { throw URLError(.cannotParseResponse) }
            readings = parsed
            loadFailed = false
            loadedAt = Date()
        } catch {
            if !Task.isCancelled { loadFailed = true }
        }
    }
}
