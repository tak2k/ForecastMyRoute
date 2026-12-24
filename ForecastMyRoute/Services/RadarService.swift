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

    /// The latest image and the five before it, ten minutes apart, oldest first.
    static func frames(endingAt latest: Date) -> [RadarFrame] {
        stride(from: 50, through: 0, by: -10).map {
            RadarFrame(date: latest.addingTimeInterval(Double($0) * -60), minutesBeforeLatest: $0)
        }
    }

    /// These layers are kept ready and answer in a fraction of a second. The same service also takes exact
    /// times, but builds those on request, which took over ten seconds a tile.
    static func tileURL(for frame: RadarFrame, x: Int, y: Int, z: Int) -> URL {
        let age = frame.minutesBeforeLatest == 0 ? "" : String(format: "-m%02dm", frame.minutesBeforeLatest)
        return URL(string: "\(base)/cache/tile.py/1.0.0/nexrad-n0q-900913\(age)/\(z)/\(x)/\(y).png")!
    }
}

struct RadarFrame: Hashable, Sendable {
    let date: Date
    let minutesBeforeLatest: Int
}

/// Downloads radar tiles and keeps them, so replaying or moving back doesn't fetch them again.
final class RadarTileLoader: @unchecked Sendable {
    static let shared = RadarTileLoader()

    // NSCache and URLSession are both safe to use from any thread.
    private let cache = NSCache<NSString, NSData>()
    private let session: URLSession

    private init() {
        cache.totalCostLimit = 40_000_000
        let configuration = URLSessionConfiguration.default
        // A layer's address stays the same while its picture changes, so only the cache above, which
        // knows each picture's time, can be trusted.
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(configuration: configuration)
    }

    func load(_ url: URL, frame: RadarFrame, completion: @escaping (Data?, (any Error)?) -> Void) {
        let key = "\(frame.date.timeIntervalSince1970) \(url.path)" as NSString
        if let cached = cache.object(forKey: key) {
            completion(cached as Data, nil)
            return
        }
        session.dataTask(with: url) { [cache] data, response, error in
            if let data, (response as? HTTPURLResponse)?.statusCode == 200 {
                cache.setObject(data as NSData, forKey: key, cost: data.count)
                completion(data, nil)
            } else {
                completion(nil, error ?? URLError(.badServerResponse))
            }
        }.resume()
    }
}

@MainActor
@Observable
final class RadarStore {
    private(set) var frames: [RadarFrame] = []
    private(set) var isUnavailable = false
    /// Some of the picture is missing, so an empty area may not mean dry weather.
    private(set) var hasMissingTiles = false

    private var checkedAt = Date.distantPast

    var latest: RadarFrame? { frames.last }

    func isOutdated(now: Date = Date()) -> Bool {
        latest.map { now.timeIntervalSince($0.date) > 30 * 60 } ?? false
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
    let frame: RadarFrame
    private let onFailure: @Sendable () -> Void

    init(frame: RadarFrame, onFailure: @escaping @Sendable () -> Void) {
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
        RadarTileLoader.shared.load(url(forTilePath: path), frame: frame) { data, error in
            if data == nil && (error as? URLError)?.code != .cancelled {
                onFailure()
            }
            result(data, error)
        }
    }
}
