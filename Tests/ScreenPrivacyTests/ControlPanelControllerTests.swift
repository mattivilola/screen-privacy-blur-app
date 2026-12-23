import XCTest
@testable import ScreenPrivacy

@MainActor
final class ControlPanelControllerTests: XCTestCase {
    func testTheClickThatDismissedThePanelDoesNotReopenIt() {
        XCTAssertTrue(ControlPanelController.isClosingClick(clickedAt: 100, closedAt: 100.01))
        XCTAssertTrue(ControlPanelController.isClosingClick(clickedAt: 100, closedAt: 100))
    }

    func testALaterClickOpensThePanelAgain() {
        XCTAssertFalse(ControlPanelController.isClosingClick(clickedAt: 101, closedAt: 100))
        XCTAssertFalse(ControlPanelController.isClosingClick(clickedAt: 101, closedAt: nil))
    }
}
