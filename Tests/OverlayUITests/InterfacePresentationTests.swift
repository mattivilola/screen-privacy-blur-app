import AppKit
import XCTest
@testable import OverlayUI

@MainActor
final class InterfacePresentationTests: XCTestCase {
    func testControlPanelPresentations() throws {
        // These renders exercise real native views. They are reviewed visually;
        // a successful render alone is not an accessibility or usability claim.
        let glare = "Turn the camera away from the bright background, or shade the lens."
        let states: [(String, ControlPanelState)] = [
            ("paused", state(title: "Paused", protected: false,
                             meter: AttentionMeterReading(statusText: "Paused", tone: .inactive, ratio: nil,
                                 detail: "Enable protection to see live head direction", coverage: 0))),
            ("looking", state(title: "Protection active",
                              meter: AttentionMeterReading(statusText: "Looking at screen", tone: .good, ratio: 0.25,
                                  detail: "Look away to try the screen cover"))),
            ("near-limit", state(title: "Protection active",
                                 meter: AttentionMeterReading(statusText: "Near the limit", tone: .caution, ratio: 0.9,
                                     detail: "You’re close to the look-away boundary"))),
            ("no-face", state(title: "Screen covered",
                              meter: AttentionMeterReading(statusText: "Strong backlight", tone: .alert, ratio: nil,
                                                           detail: glare))),
            ("alarm", state(title: "ALARM!", message: "Turn off Alarm mode or press ⌥⌘P", alarm: true,
                            meter: AttentionMeterReading(statusText: "Looking away", tone: .alert, ratio: 1.3,
                                detail: "Face the camera to uncover your screen")))
        ]
        let appearance = try XCTUnwrap(NSAppearance(named: .darkAqua))
        for (name, state) in states {
            let panel = makeControlPanel()
            panel.update(state)
            try render(panel, appearance: appearance, name: "panel-" + name)
        }
        let panel = makeControlPanel()
        panel.showPage(.alarmSettings)
        panel.update(state(title: "Alarm mode", alarm: true, meter: ControlPanelState().meter))
        try render(panel, appearance: appearance, name: "panel-alarm-settings")
    }

    func testReadableDialogsInSystemAppearances() throws {
        for (name, appearanceName) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua),
                                      ("contrast-light", .accessibilityHighContrastAqua), ("contrast-dark", .accessibilityHighContrastDarkAqua)] {
            let appearance = try XCTUnwrap(NSAppearance(named: appearanceName))
            let explanation = ExplanationView(items: [
                ExplanationItem(symbol: "camera", title: "Camera stays on this Mac", message: "The camera runs while protection is on. Frames are processed here and never saved."),
                ExplanationItem(symbol: "rectangle.on.rectangle", title: "A frozen, blurred cover", message: "Allow Screen Recording for a blurred snapshot. Without it, the cover is opaque."),
                ExplanationItem(symbol: "hand.raised", title: "You stay in control", message: "Pause from the menu bar or press ⌥⌘P. Anyone facing the camera can uncover the screen; this is not a lock.")
            ])
            let message = MessageEditor().makeAccessoryView()
            for (suffix, view) in [("welcome", explanation), ("message", message)] {
                let canvas = InterfaceCanvas(frame: NSRect(x: 0, y: 0, width: view.frame.width + 40, height: view.frame.height + 40))
                view.frame.origin = NSPoint(x: 20, y: 20)
                canvas.addSubview(view)
                try render(canvas, appearance: appearance, name: name + "-" + suffix)
            }
        }
    }

    private func state(title: String, message: String? = nil, protected: Bool = true, alarm: Bool = false,
                       meter: AttentionMeterReading) -> ControlPanelState {
        var state = ControlPanelState()
        state.title = title
        state.message = message
        state.meter = meter
        state.protectionEnabled = protected
        state.mood = title == "ALARM!" ? .alarm : (protected ? .watching : .paused)
        state.alarmOn = alarm
        state.alarmStatus = !alarm ? "Off. Face the screen, then look away to arm."
            : (title == "ALARM!" ? "ALARM! · turn off Alarm mode or press ⌥⌘P" : "Alarm armed · sensing laptop movement")
        state.sensorStatus = alarm ? "Motion sensor ready" : "Motion sensor checked when Alarm mode starts"
        state.powerStatus = alarm ? "Approve Screen Privacy in System Settings → Login Items for closed-lid keep awake"
            : "Keep awake starts with Alarm mode"
        state.cameraName = "FaceTime HD Camera"
        state.canCheckForUpdates = true
        return state
    }

    /// Renders at Retina scale whatever display the tests run on.
    private func render(_ view: NSView, appearance: NSAppearance, name: String) throws {
        view.appearance = appearance
        view.layoutSubtreeIfNeeded()
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width * 2),
            pixelsHigh: Int(view.bounds.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = view.bounds.size
        appearance.performAsCurrentDrawingAppearance { view.cacheDisplay(in: view.bounds, to: rep) }
        print("Rendered \(name): \(view.bounds.width) × \(view.bounds.height)")
        if let directory = ProcessInfo.processInfo.environment["SCREEN_PRIVACY_RENDER_DIR"] {
            let url = URL(fileURLWithPath: directory)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: url.appendingPathComponent(name + ".png"))
        }
    }
}

@MainActor
private final class InterfaceCanvas: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { NSColor.windowBackgroundColor.setFill(); bounds.fill() }
}
