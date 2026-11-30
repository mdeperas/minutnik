import XCTest
@testable import Minutnik

final class SkyTests: XCTestCase {
    func testTwinkleFadesInHoldsAndFadesOutOverNineSeconds() {
        let at = { (time: TimeInterval) in Sky.twinkleOpacity(at: time, delay: 0) }
        XCTAssertEqual(at(0), 0, accuracy: 1e-9)
        XCTAssertEqual(at(4), 1, accuracy: 1e-9)
        XCTAssertEqual(at(8.5), 0, accuracy: 1e-9)
        XCTAssertEqual(at(9 + 4), 1, accuracy: 1e-9)
        XCTAssertEqual(Sky.twinkleOpacity(at: 0, delay: 4), 1, accuracy: 1e-9)
    }

    func testTwinkleNeverFlashes() {
        let samples = stride(from: 0.0, to: 18, by: 1 / Sky.framesPerSecond).map { Sky.twinkleOpacity(at: $0, delay: 0) }
        let steepest = zip(samples, samples.dropFirst()).map { abs($1 - $0) }.max() ?? 0
        XCTAssertLessThan(steepest * Sky.framesPerSecond, 1)
    }

    func testReduceMotionKeepsSkyStill() {
        XCTAssertEqual(Sky.twinkleOpacity(at: nil, delay: 3), Sky.stillTwinkle)
        XCTAssertEqual(Sky.clouds.map { Sky.cloudX($0, at: nil) }, Sky.clouds.map(\.stillX))
        XCTAssertEqual(Constellation.starOpacity(index: 5, at: nil), 1)
        XCTAssertEqual(Constellation.lineDrawn(index: 5, at: nil), 1)
        XCTAssertEqual(Constellation.centerScale(at: nil), 0.8)
    }

    func testCloudsDriftAcrossAndWrap() {
        let cloud = Sky.clouds[0]
        XCTAssertEqual(Sky.cloudX(cloud, at: cloud.start), Sky.cloudFrom, accuracy: 1e-9)
        XCTAssertEqual(Sky.cloudX(cloud, at: cloud.start + cloud.period / 2), (Sky.cloudFrom + Sky.cloudTo) / 2, accuracy: 1e-9)
        XCTAssertEqual(Sky.cloudX(cloud, at: cloud.start + cloud.period), Sky.cloudFrom, accuracy: 1e-9)
    }

    func testConstellationLightsStarsOneAfterAnother() {
        XCTAssertEqual(Constellation.starOpacity(index: 0, at: 0), 0.2, accuracy: 1e-9)
        XCTAssertEqual(Constellation.starOpacity(index: 0, at: 1), 1, accuracy: 1e-9)
        XCTAssertEqual(Constellation.starOpacity(index: 7, at: 1), 0.2, accuracy: 1e-9)
        XCTAssertEqual(Constellation.lineDrawn(index: 1, at: 0.2 + 0.96), 1, accuracy: 1e-9)
        XCTAssertEqual(Constellation.centerScale(at: 3.2), 1, accuracy: 1e-9)
    }
}
