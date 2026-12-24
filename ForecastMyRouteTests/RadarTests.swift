import XCTest
@testable import ForecastMyRoute

final class RadarTests: XCTestCase {
    func testFramesUseTheReadyMadeLayers() throws {
        let json = Data(#"{"meta": {"vcp": null, "product": "N0Q", "valid": "2026-12-23T00:05:00Z"}}"#.utf8)
        let latest = try RadarSource.parseLatest(json)
        let frames = RadarSource.frames(endingAt: latest)

        XCTAssertEqual(frames.count, 6)
        XCTAssertEqual(frames.last?.date, latest)
        XCTAssertEqual(frames[0].date, latest.addingTimeInterval(-50 * 60))
        XCTAssertEqual(
            RadarSource.tileURL(for: frames[0], x: 4, y: 6, z: 4).absoluteString,
            "https://mesonet.agron.iastate.edu/cache/tile.py/1.0.0/nexrad-n0q-900913-m50m/4/4/6.png"
        )
        XCTAssertEqual(
            RadarSource.tileURL(for: frames[5], x: 4, y: 6, z: 4).absoluteString,
            "https://mesonet.agron.iastate.edu/cache/tile.py/1.0.0/nexrad-n0q-900913/4/4/6.png"
        )
    }

    func testCoverageIsTheLower48() {
        XCTAssertTrue(RadarSource.covers(Coordinate(latitude: 30.19, longitude: -82.64)))
        XCTAssertFalse(RadarSource.covers(Coordinate(latitude: 61.2, longitude: -149.9)))
        XCTAssertFalse(RadarSource.covers(Coordinate(latitude: 51.5, longitude: -0.1)))
    }
}
