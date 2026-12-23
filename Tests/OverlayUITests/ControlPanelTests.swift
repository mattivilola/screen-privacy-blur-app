import AppKit
import XCTest
@testable import OverlayUI

/// Records which panel actions fired.
@MainActor
final class ActionLog {
    var fired: [String] = []

    var actions: ControlPanelActions {
        func record(_ name: String) -> @MainActor () -> Void { { self.fired.append(name) } }
        return ControlPanelActions(
            toggleProtection: record("protection"), toggleAlarm: record("alarm"),
            chooseCamera: { _ in self.fired.append("camera") }, editMessage: record("message"),
            previewCover: record("preview"), screenPermission: record("permission"),
            toggleLaunchAtLogin: record("login"), testMotionSensor: record("sensorTest"),
            toggleTamperAlarm: record("tamper"), prepareLidClosed: record("lid"), testAlarm: record("siren"),
            about: record("about"), checkForUpdates: record("updates"), quit: record("quit"), close: record("close"))
    }
}

@MainActor
func makeControlPanel(log: ActionLog = ActionLog()) -> ControlPanelView {
    func slider(_ title: String, _ left: String, _ right: String, _ value: Double,
                _ valueText: String, _ detail: String) -> SettingSliderView {
        SettingSliderView(title: title, leftLabel: left, rightLabel: right, accessibilityLabel: title,
                          toolTip: title, value: value,
                          describe: { _ in SettingReading(valueText: valueText, tierName: "", tone: .balanced, detail: detail) },
                          onChange: { _ in })
    }
    let sliders = ControlPanelSliders(
        headMovement: slider("Head movement", "Stricter", "More forgiving", 0.5, "50% · Balanced",
                             "Room for small, natural head movements"),
        blur: slider("Blur level", "Heavy blur", "Readable", 0.5, "Medium", "A softer view of the frozen screen"),
        sensitivity: slider("Sensitivity", "Less sensitive", "More sensitive", 0.5, "50% · Balanced",
                            "Find your balance with the silent test"),
        sirenVolume: slider("Siren volume", "Quiet", "Maximum", 1, "100%", "Previous speaker settings return afterward"),
        timeToLeave: slider("Time to leave", "3 seconds", "30 seconds", 0.26, "10 s", "Looking back cancels the countdown"))
    return ControlPanelView(sliders: sliders, recoveryFraction: 0.8, actions: log.actions)
}

@MainActor
func descendants<T: NSView>(of view: NSView, as type: T.Type = T.self) -> [T] {
    view.subviews.flatMap { ($0 as? T).map { [$0] } ?? [] + descendants(of: $0, as: type) }
}

@MainActor
final class ControlPanelTests: XCTestCase {
    private let log = ActionLog()
    private lazy var panel = makeControlPanel(log: log)

    private func control(_ label: String) throws -> PanelControl {
        try XCTUnwrap(descendants(of: panel, as: PanelControl.self).first { $0.accessibilityLabel() == label }, label)
    }

    private func press(_ labels: [String]) throws {
        for label in labels { try control(label).performClick(nil) }
    }

    func testEveryActionIsReachable() throws {
        var state = ControlPanelState()
        state.canCheckForUpdates = true
        panel.update(state)
        try press(["Enable protection", "Alarm mode", "Camera", "Screen message…", "Preview cover for 5 seconds",
                   "Blurred cover permission…", "Launch at Login", "About Screen Privacy…", "Check for Updates…",
                   "Quit Screen Privacy", "Alarm settings"])
        XCTAssertEqual(panel.page, .alarmSettings)
        try press(["Test motion sensor…", "Alarm on closed lid or camera loss", "Keep awake with the lid closed…",
                   "Test siren and flashing for 3 seconds", "Back to main panel"])
        XCTAssertEqual(panel.page, .main)
        XCTAssertEqual(log.fired, ["protection", "alarm", "camera", "message", "preview", "permission", "login",
                                   "about", "updates", "quit", "sensorTest", "tamper", "lid", "siren"])
    }

    func testDisabledControlsDoNotFire() throws {
        var state = ControlPanelState()
        state.canToggleProtection = false
        state.actionsEnabled = false
        state.canCheckForUpdates = false
        panel.update(state)
        let main = ["Enable protection", "Alarm mode", "Preview cover for 5 seconds", "Check for Updates…"]
        for label in main { XCTAssertFalse(try control(label).isEnabled, label) }
        try press(main)
        panel.showPage(.alarmSettings)
        XCTAssertFalse(try control("Test siren and flashing for 3 seconds").isEnabled)
        try press(["Test siren and flashing for 3 seconds"])
        XCTAssertEqual(log.fired, [])
    }

    func testTogglesExposeSwitchAccessibility() throws {
        var state = ControlPanelState()
        state.alarmOn = true
        panel.update(state)
        let row = try control("Alarm mode")
        XCTAssertEqual(row.accessibilityRole(), .checkBox)
        XCTAssertEqual(row.accessibilitySubrole(), .switch)
        XCTAssertEqual(row.accessibilityValue() as? NSNumber, true)
        XCTAssertTrue(row.accessibilityPerformPress())
        XCTAssertEqual(log.fired, ["alarm"])
    }

    func testPrimaryButtonFollowsProtection() throws {
        var state = ControlPanelState()
        state.protectionEnabled = true
        panel.update(state)
        XCTAssertEqual((try control("Pause protection") as? PanelButton)?.style, .quiet)
    }

    func testLongLightingAdviceFitsTheReservedMessageLines() throws {
        for advice in ["Shade the lens or turn the camera away from bright light.",
                       "Turn the camera away from the bright background, or shade the lens."] {
            var state = ControlPanelState()
            state.meter = AttentionMeterReading(statusText: "Possible sun glare", tone: .alert, ratio: nil, detail: advice)
            panel.update(state)
            let label = try XCTUnwrap(descendants(of: panel, as: NSTextField.self).first { $0.stringValue == advice })
            let needed = label.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: label.frame.width, height: 1000)).height
            XCTAssertLessThanOrEqual(try XCTUnwrap(needed), label.frame.height)
        }
    }

    func testLongStatusTextsDoNotChangeThePageHeight() {
        let height = panel.frame.height
        var state = ControlPanelState()
        let long = String(repeating: "a long explanation of what happened ", count: 8)
        state.title = long
        state.message = long
        state.alarmStatus = long
        state.cameraName = long
        panel.update(state)
        XCTAssertEqual(panel.frame.height, height)
    }

    func testAlarmPageGrowsWithItsStatusLines() {
        panel.showPage(.alarmSettings)
        let height = panel.frame.height
        var sizes: [NSSize] = []
        panel.onSizeChange = { sizes.append($0) }
        var state = ControlPanelState()
        state.powerStatus = "Approve Screen Privacy in System Settings → Login Items for closed-lid keep awake · display sleep prevention unavailable"
        panel.update(state)
        XCTAssertGreaterThan(panel.frame.height, height)
        XCTAssertEqual(sizes.last, panel.frame.size)
    }

    func testTallPagesScrollWithinTheAvailableHeight() {
        panel.maximumHeight = 400
        XCTAssertEqual(panel.frame.height, 400)
        XCTAssertEqual(descendants(of: panel, as: NSScrollView.self).count, 1)
        panel.maximumHeight = 2000
        XCTAssertTrue(descendants(of: panel, as: NSScrollView.self).isEmpty)
    }

    func testEscapeGoesBackThenClosesAndCommandQQuits() throws {
        func press(_ code: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags = []) throws {
            let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: 0, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
            XCTAssertTrue(panel.performKeyEquivalent(with: event))
        }
        panel.showPage(.alarmSettings)
        try press(53, "\u{1b}")
        XCTAssertEqual(panel.page, .main)
        XCTAssertEqual(log.fired, [])
        try press(53, "\u{1b}")
        try press(12, "q", .command)
        XCTAssertEqual(log.fired, ["close", "quit"])
    }

    func testStatusHidesWhenItRepeatsTheTitle() throws {
        var state = ControlPanelState()
        panel.update(state)
        let status = try XCTUnwrap(descendants(of: panel, as: NSTextField.self)
            .filter { $0.stringValue == "Paused" }.last)
        XCTAssertTrue(status.isHidden)
        state.meter = AttentionMeterReading(statusText: "Looking at screen", tone: .good, ratio: 0.2, detail: "")
        state.title = "Protection active"
        panel.update(state)
        XCTAssertFalse(status.isHidden)
    }

    func testCoverButtonsShareTheirSidePadding() throws {
        let message = try XCTUnwrap(control("Screen message…") as? PanelButton)
        let preview = try XCTUnwrap(control("Preview cover for 5 seconds") as? PanelButton)
        let padding = (message.frame.width - message.contentFittingWidth) / 2
        XCTAssertGreaterThanOrEqual(padding, 9)
        XCTAssertEqual((preview.frame.width - preview.contentFittingWidth) / 2, padding, accuracy: 0.5)
        XCTAssertEqual(preview.frame.maxX, PanelTheme.contentWidth - 8, accuracy: 0.5)
    }

    func testEverySymbolExists() {
        for name in ["play.circle", "pause.circle", "bell.badge", "slider.horizontal.3", "chevron.right", "chevron.left",
                     "chevron.up.chevron.down", "camera", "text.bubble", "eye", "rectangle.dashed.badge.record",
                     "person.crop.circle.badge.checkmark", "info.circle", "arrow.triangle.2.circlepath", "power",
                     "sensor.tag.radiowaves.forward", "moon.zzz", "waveform.path", "laptopcomputer.slash",
                     "laptopcomputer", "speaker.wave.3"] {
            XCTAssertNotNil(NSImage(systemSymbolName: name, accessibilityDescription: nil), name)
        }
    }
}
