import Foundation
import MapKit
import Observation

/// National Weather Service radar images for the lower 48 states, served as map tiles by
/// Iowa State University's Iowa Environmental Mesonet. Free, including for commercial use.
enum RadarSource {
    private static let base = "https://mesonet.agron.iastate.edu"
    static let latestURL = URL(string: "\(base)/data/gis/images/4326/USCOMP/n0q_0.json")!

    private struct Latest: Decodable {
        struct Meta: Decodable { let valid: String }
        let meta: Meta
    }

    static func covers(_ coordinate: Coordinate) -> Bool {
        (24.0...50.0).contains(coordinate.latitude) && (-126.0 ... -66.0).contains(coordinate.longitude)
    }

    static func parseLatest(_ data: Data) throws -> Date {
        let raw = try JSONDecoder().decode(Latest.self, from: data).meta.valid
        guard let date = ISO8601DateFormatter().date(from: raw) else {
            throw URLError(.cannotParseResponse)
        }
        return date
    }

    /// The past hour in ten-minute steps, oldest first.
    static func frames(endingAt latest: Date) -> [Date] {
        (0...6).reversed().map { latest.addingTimeInterval(Double($0) * -600) }
    }

    static func tileURL(for frame: Date, x: Int, y: Int, z: Int) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMddHHmm"
        return URL(string: "\(base)/cache/tile.py/1.0.0/ridge::USCOMP-N0Q-\(formatter.string(from: frame))/\(z)/\(x)/\(y).png")!
    }
}

@MainActor
@Observable
final class RadarStore {
    private(set) var frames: [Date] = []
    private(set) var isUnavailable = false
    /// Some of the picture is missing, so an empty area may not mean dry weather.
    private(set) var hasMissingTiles = false

    private var checkedAt = Date.distantPast

    var latest: Date? { frames.last }

    func isOutdated(now: Date = Date()) -> Bool {
        latest.map { now.timeIntervalSince($0) > 30 * 60 } ?? false
    }

    func load(force: Bool = false) async {
        guard force || Date().timeIntervalSince(checkedAt) > 5 * 60 else { return }
        do {
            var request = URLRequest(url: RadarSource.latestURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let latest = try RadarSource.parseLatest(data)
            hasMissingTiles = false
            isUnavailable = false
            frames = RadarSource.frames(endingAt: latest)
            checkedAt = Date()
        } catch {
            if Task.isCancelled { return }
            // Old images could pass for current ones, so show none.
            frames = []
            isUnavailable = true
        }
    }

    func tileFailed() {
        if !hasMissingTiles { hasMissingTiles = true }
    }
}

/// One radar image as a map layer.
final class RadarTileOverlay: MKTileOverlay {
    let frame: Date
    private let onFailure: @Sendable () -> Void

    init(frame: Date, onFailure: @escaping @Sendable () -> Void) {
        self.frame = frame
        self.onFailure = onFailure
        super.init(urlTemplate: nil)
        canReplaceMapContent = false
    }

    override func url(forTilePath path: MKTileOverlayPath) -> URL {
        RadarSource.tileURL(for: frame, x: path.x, y: path.y, z: path.z)
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, (any Error)?) -> Void) {
        let onFailure = onFailure
        URLSession.shared.dataTask(with: url(forTilePath: path)) { data, response, error in
            if (error as? URLError)?.code == .cancelled {
                result(nil, error)
            } else if let data, (response as? HTTPURLResponse)?.statusCode == 200 {
                result(data, nil)
            } else {
                onFailure()
                result(nil, error ?? URLError(.badServerResponse))
            }
        }.resume()
    }
}
