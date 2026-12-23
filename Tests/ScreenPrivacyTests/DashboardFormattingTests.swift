import XCTest
@testable import ScreenPrivacy

final class DashboardFormattingTests: XCTestCase {
    func testStatusSplitsAtTheFirstSeparatorAndCapitalisesTheExplanation() {
        let parts = DashboardFormatting.statusParts("Covered · camera error; pause to retry · again")
        XCTAssertEqual(parts.title, "Covered")
        XCTAssertEqual(parts.message, "Camera error; pause to retry · again")
    }

    func testStatusWithoutSeparatorHasNoExplanation() {
        let parts = DashboardFormatting.statusParts("Protection active")
        XCTAssertEqual(parts.title, "Protection active")
        XCTAssertNil(parts.message)
    }

    func testPausedUncoversTheStage() {
        let reading = DashboardFormatting.attentionReading(protectionEnabled: false, suspended: false,
                                                           analysis: nil, now: 0, tolerance: 0.5)
        XCTAssertEqual(reading.coverage, 0)
    }
}
