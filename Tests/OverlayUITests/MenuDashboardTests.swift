import XCTest
@testable import OverlayUI

final class MenuDashboardTests: XCTestCase {
    func testFillFractionScalesAndClamps() {
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: 0), 0)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: 0.75), 0.5, accuracy: 1e-9)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: 1), 1 / 1.5, accuracy: 1e-9)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: 1.5), 1)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: 4), 1)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: -0.3), 0)
    }

    func testFillFractionIsEmptyForNonFiniteRatios() {
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: .nan), 0)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: .infinity), 0)
        XCTAssertEqual(AttentionMeterScale.fillFraction(for: -.infinity), 0)
    }

    func testToneBoundaries() {
        let recovery = 0.8
        XCTAssertEqual(AttentionMeterScale.tone(forRatio: 0, recoveryFraction: recovery), .good)
        XCTAssertEqual(AttentionMeterScale.tone(forRatio: 0.8, recoveryFraction: recovery), .good)
        XCTAssertEqual(AttentionMeterScale.tone(forRatio: 0.800_001, recoveryFraction: recovery), .caution)
        XCTAssertEqual(AttentionMeterScale.tone(forRatio: 1, recoveryFraction: recovery), .caution)
        XCTAssertEqual(AttentionMeterScale.tone(forRatio: 1.000_001, recoveryFraction: recovery), .alert)
        XCTAssertEqual(AttentionMeterScale.tone(forRatio: 3, recoveryFraction: recovery), .alert)
    }

    func testReadingCoverageFollowsTheMeterAndCoversTheScreenWithoutAFace() {
        XCTAssertEqual(reading(ratio: nil).coverage, 1)
        XCTAssertEqual(reading(ratio: 0).coverage, 0)
        XCTAssertEqual(reading(ratio: 1).coverage, 2.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(reading(ratio: 4).coverage, 1)
    }

    func testGlassReachesTheEyeAtTheLimitAndClearsItAtHalfTheLimit() {
        let geometry = EyeStageGeometry(size: CGSize(width: 352, height: 112))
        XCTAssertEqual(geometry.glassEdge(coverage: reading(ratio: 1).coverage), geometry.eyeRect.minX, accuracy: 1e-9)
        XCTAssertEqual(geometry.glassEdge(coverage: reading(ratio: 0.5).coverage), geometry.eyeRect.maxX, accuracy: 1e-9)
        XCTAssertEqual(geometry.tickX(ratio: 1), geometry.eyeRect.minX, accuracy: 1e-9)
        // A sliver stays parked at the right edge.
        XCTAssertEqual(geometry.glassEdge(coverage: 0), 352 * 0.94, accuracy: 1e-9)
    }

    private func reading(ratio: Double?) -> AttentionMeterReading {
        AttentionMeterReading(statusText: "", tone: .good, ratio: ratio, detail: "")
    }
}
