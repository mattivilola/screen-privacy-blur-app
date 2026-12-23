import AppKit

/// Everything the control panel shows; the app derives it and the panel only renders it.
public struct ControlPanelState: Equatable, Sendable {
    public var title = "Paused"
    /// nil lets the live meter's guidance explain the title.
    public var message: String?
    public var meter = AttentionMeterReading(statusText: "Paused", tone: .inactive, ratio: nil, detail: "", coverage: 0)
    public var mood = EyeStageView.Mood.paused
    public var protectionEnabled = false
    public var canToggleProtection = true
    public var alarmOn = false
    public var alarmStatus = ""
    public var alarmToolTip: String?
    /// False while the motion sensor diagnostic owns the app.
    public var actionsEnabled = true
    public var tamperAlarm = true
    public var sensorStatus = ""
    public var sensorToolTip: String?
    public var powerStatus = ""
    public var cameraName = "Automatic"
    public var launchAtLogin = false
    public var canCheckForUpdates = false

    public init() {}
}

public struct ControlPanelActions {
    public var toggleProtection, toggleAlarm: @MainActor () -> Void
    /// Receives the camera row to anchor the pop-up menu to.
    public var chooseCamera: @MainActor (NSView) -> Void
    public var editMessage, previewCover, screenPermission, toggleLaunchAtLogin: @MainActor () -> Void
    public var testMotionSensor, toggleTamperAlarm, prepareLidClosed, testAlarm: @MainActor () -> Void
    public var about, checkForUpdates, quit, close: @MainActor () -> Void

    public init(toggleProtection: @escaping @MainActor () -> Void, toggleAlarm: @escaping @MainActor () -> Void,
                chooseCamera: @escaping @MainActor (NSView) -> Void, editMessage: @escaping @MainActor () -> Void,
                previewCover: @escaping @MainActor () -> Void, screenPermission: @escaping @MainActor () -> Void,
                toggleLaunchAtLogin: @escaping @MainActor () -> Void, testMotionSensor: @escaping @MainActor () -> Void,
                toggleTamperAlarm: @escaping @MainActor () -> Void, prepareLidClosed: @escaping @MainActor () -> Void,
                testAlarm: @escaping @MainActor () -> Void, about: @escaping @MainActor () -> Void,
                checkForUpdates: @escaping @MainActor () -> Void, quit: @escaping @MainActor () -> Void,
                close: @escaping @MainActor () -> Void) {
        self.toggleProtection = toggleProtection; self.toggleAlarm = toggleAlarm
        self.chooseCamera = chooseCamera; self.editMessage = editMessage
        self.previewCover = previewCover; self.screenPermission = screenPermission
        self.toggleLaunchAtLogin = toggleLaunchAtLogin; self.testMotionSensor = testMotionSensor
        self.toggleTamperAlarm = toggleTamperAlarm; self.prepareLidClosed = prepareLidClosed
        self.testAlarm = testAlarm; self.about = about
        self.checkForUpdates = checkForUpdates; self.quit = quit; self.close = close
    }
}

/// The app's setting sliders, which carry their own wording and live readings.
public struct ControlPanelSliders {
    let headMovement, blur, sensitivity, sirenVolume, timeToLeave: SettingSliderView

    public init(headMovement: SettingSliderView, blur: SettingSliderView, sensitivity: SettingSliderView,
                sirenVolume: SettingSliderView, timeToLeave: SettingSliderView) {
        self.headMovement = headMovement; self.blur = blur; self.sensitivity = sensitivity
        self.sirenVolume = sirenVolume; self.timeToLeave = timeToLeave
    }
}

/// The status item's control panel: a main page and an alarm settings page.
@MainActor
public final class ControlPanelView: NSView {
    public enum Page: Sendable { case main, alarmSettings }

    public private(set) var page = Page.main
    /// Taller pages scroll; the controller sets this from the screen.
    public var maximumHeight = CGFloat.greatestFiniteMagnitude { didSet { if maximumHeight != oldValue { showPage(page) } } }
    public var onSizeChange: ((NSSize) -> Void)?
    private let actions: ControlPanelActions
    private let mainPage: MainPage
    private let settingsPage: SettingsPage
    private var container: NSView?

    public override var isFlipped: Bool { true }
    public override var acceptsFirstResponder: Bool { true }

    public init(sliders: ControlPanelSliders, recoveryFraction: Double, actions: ControlPanelActions) {
        self.actions = actions
        mainPage = MainPage(sliders: sliders, recoveryFraction: recoveryFraction, actions: actions)
        settingsPage = SettingsPage(sliders: sliders, actions: actions)
        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.width, height: 1))
        mainPage.openSettings = { [weak self] in self?.showPage(.alarmSettings) }
        settingsPage.goBack = { [weak self] in self?.showPage(.main) }
        showPage(.main)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public func update(_ state: ControlPanelState) {
        mainPage.update(state)
        let height = settingsPage.frame.height
        settingsPage.update(state)
        if page == .alarmSettings, height != settingsPage.frame.height { showPage(page) }
    }

    public func showPage(_ newPage: Page) {
        let changed = page != newPage
        page = newPage
        let content: NSView = page == .main ? mainPage : settingsPage
        let size = NSSize(width: PanelTheme.width, height: min(content.frame.height, maximumHeight))
        let scrolls = content.frame.height > size.height
        let previous = (container as? NSScrollView)?.documentView ?? container
        if previous !== content || scrolls != (container is NSScrollView) {
            container?.removeFromSuperview()
            (container as? NSScrollView)?.documentView = nil
            content.setFrameOrigin(.zero)
            if scrolls {
                let scroll = NSScrollView()
                scroll.drawsBackground = false
                scroll.hasVerticalScroller = true
                scroll.scrollerStyle = .overlay
                scroll.horizontalScrollElasticity = .none
                scroll.documentView = content
                container = scroll
            } else {
                container = content
            }
            addSubview(container!)
        }
        let resized = size != frame.size
        setFrameSize(size)
        needsLayout = true
        needsDisplay = true
        if resized || changed { onSizeChange?(size) }
        if changed { window?.makeFirstResponder(self); window?.recalculateKeyViewLoop() }
    }

    /// With full-size popover content the background reaches into the arrow; controls stay below it.
    public override func layout() {
        super.layout()
        let area = safeAreaRect
        container?.frame = NSRect(x: area.minX, y: area.minY, width: area.width,
                                  height: container is NSScrollView ? area.height : (container?.frame.height ?? 0))
    }

    public override func draw(_ dirtyRect: NSRect) {
        PanelTheme.base.setFill()
        bounds.fill()
        // The arrow continues the top of the page beneath it.
        (page == .main ? PanelTheme.stageTop : PanelTheme.base).setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: safeAreaRect.minY).fill()
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if event.keyCode == 53, modifiers.isEmpty {
            if page == .alarmSettings { showPage(.main) } else { actions.close() }
            return true
        }
        if modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "q" {
            actions.quit()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class MainPage: NSView {
    var openSettings: (() -> Void)?
    private let stage: EyeStageView
    private let titleField = makePanelLabel(size: 18, weight: .semibold)
    private let statusField = makePanelLabel(size: 12, weight: .medium, alignment: .right)
    private let messageField = makePanelLabel(size: 12, color: PanelTheme.textSecondary, wraps: true)
    private let primary: PanelButton
    private let alarmRow: PanelRow
    private lazy var cameraRow: PanelRow = PanelRow(symbol: "camera", title: "Camera", accessory: .value("Automatic")) {
        [weak self] in
        guard let self else { return }
        self.chooseCamera(self.cameraRow)
        // Menu tracking swallows the mouse-exited event.
        self.cameraRow.refreshHover()
    }
    private let chooseCamera: @MainActor (NSView) -> Void
    private let launchRow: PanelRow
    private let previewButton: PanelButton
    private let updatesButton: PanelButton
    private static let textInset: CGFloat = 16
    private static let textWidth = PanelTheme.width - textInset * 2
    private var footerTop: CGFloat = 0

    override var isFlipped: Bool { true }

    init(sliders: ControlPanelSliders, recoveryFraction: Double, actions: ControlPanelActions) {
        stage = EyeStageView(recoveryFraction: recoveryFraction)
        primary = PanelButton(frame: NSRect(x: 0, y: 0, width: PanelTheme.contentWidth, height: 34),
                              symbol: "play.circle", title: "Enable protection", style: .primary,
                              shortcut: "⌥⌘P", handler: actions.toggleProtection)
        alarmRow = PanelRow(symbol: "bell.badge", title: "Alarm mode", subtitle: "", accessory: .toggle(false),
                            handler: actions.toggleAlarm)
        launchRow = PanelRow(symbol: "person.crop.circle.badge.checkmark", title: "Launch at Login",
                             accessory: .toggle(false), handler: actions.toggleLaunchAtLogin)
        let coverButtons = NSView(frame: NSRect(x: 0, y: 0, width: PanelTheme.contentWidth, height: 46))
        let messageButton = PanelButton(frame: .zero, symbol: "text.bubble", title: "Screen message…",
                                        style: .quiet, handler: actions.editMessage)
        previewButton = PanelButton(frame: .zero, symbol: "eye", title: "Preview for 5 seconds", style: .quiet,
                                    handler: actions.previewCover)
        // Each button is as wide as its content plus the same side padding.
        let padding = (PanelTheme.contentWidth - 8 * 2 - 6
            - messageButton.contentFittingWidth - previewButton.contentFittingWidth) / 4
        messageButton.frame = NSRect(x: 8, y: 8, width: messageButton.contentFittingWidth + padding * 2, height: 30)
        previewButton.frame = NSRect(x: messageButton.frame.maxX + 6, y: 8,
                                     width: previewButton.contentFittingWidth + padding * 2, height: 30)
        previewButton.setAccessibilityLabel("Preview cover for 5 seconds")
        previewButton.toolTip = "Preview cover for 5 seconds"
        coverButtons.addSubview(messageButton)
        coverButtons.addSubview(previewButton)

        func footerButton(_ symbol: String, _ title: String, _ handler: @escaping @MainActor () -> Void) -> PanelButton {
            let button = PanelButton(frame: .zero, symbol: symbol, title: title, style: .plain, handler: handler)
            button.setFrameSize(NSSize(width: button.contentFittingWidth + 16, height: 28))
            return button
        }
        let aboutButton = footerButton("info.circle", "About", actions.about)
        aboutButton.setAccessibilityLabel("About Screen Privacy…")
        updatesButton = footerButton("arrow.triangle.2.circlepath", "Updates", actions.checkForUpdates)
        updatesButton.setAccessibilityLabel("Check for Updates…")
        updatesButton.toolTip = "Check for Updates…"
        let quitButton = footerButton("power", "Quit", actions.quit)
        quitButton.setAccessibilityLabel("Quit Screen Privacy")
        quitButton.toolTip = "Quit Screen Privacy (⌘Q)"

        chooseCamera = actions.chooseCamera
        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.width, height: 0))

        addSubview(stage)
        var y = stage.frame.maxY + 4
        titleField.frame = textFrame(x: Self.textInset, y: y, width: Self.textWidth, height: 23)
        statusField.frame = textFrame(x: Self.textInset, y: y, width: Self.textWidth, height: 16)
        statusField.frame.origin.y = y + titleField.firstBaselineOffsetFromTop - statusField.firstBaselineOffsetFromTop
        messageField.maximumNumberOfLines = 2
        messageField.frame = textFrame(x: Self.textInset, y: y + 25, width: Self.textWidth, height: 32)
        [titleField, statusField, messageField].forEach(addSubview)
        // The stage already speaks for the live meter.
        statusField.setAccessibilityElement(false)
        y = messageField.frame.maxY + 8

        func place(_ view: NSView) {
            view.setFrameOrigin(NSPoint(x: PanelTheme.padding, y: y))
            addSubview(view)
            y = view.frame.maxY + PanelTheme.groupSpacing
        }
        place(primary)
        place(PanelGroupView(rows: [alarmRow, PanelRow(symbol: "slider.horizontal.3", title: "Alarm settings",
            accessory: .chevron) { [weak self] in self?.openSettings?() }]))
        place(PanelGroupView(rows: [sliders.headMovement, cameraRow, sliders.blur, coverButtons]))
        place(PanelGroupView(rows: [PanelRow(symbol: "rectangle.dashed.badge.record",
            title: "Blurred cover permission…", handler: actions.screenPermission), launchRow]))

        footerTop = y - 2
        let footerY = footerTop + 6
        aboutButton.setFrameOrigin(NSPoint(x: 8, y: footerY))
        updatesButton.setFrameOrigin(NSPoint(x: aboutButton.frame.maxX + 4, y: footerY))
        quitButton.setFrameOrigin(NSPoint(x: PanelTheme.width - 8 - quitButton.frame.width, y: footerY))
        [aboutButton, updatesButton, quitButton].forEach(addSubview)
        setFrameSize(NSSize(width: PanelTheme.width, height: footerY + 28 + 6))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(_ state: ControlPanelState) {
        stage.update(state.meter, mood: state.mood)

        let message = state.message ?? state.meter.detail
        if messageField.stringValue != message { messageField.stringValue = message; messageField.toolTip = message }
        if titleField.stringValue != state.title || statusField.stringValue != state.meter.statusText {
            titleField.stringValue = state.title
            titleField.toolTip = state.title
            statusField.stringValue = state.meter.statusText
            statusField.toolTip = state.meter.statusText
            // A status that only repeats the title says nothing more.
            statusField.isHidden = state.meter.statusText == state.title
            // The title keeps its full width; the live status takes what is left.
            let rowWidth = Self.textWidth + PanelTheme.labelBleed * 2
            let titleWidth = min(rowWidth, ceil(titleField.cell?.cellSize.width ?? rowWidth))
            titleField.setFrameSize(NSSize(width: titleWidth, height: titleField.frame.height))
            statusField.frame.origin.x = titleField.frame.minX + titleWidth + 8
            statusField.frame.size.width = max(0, rowWidth - titleWidth - 8)
        }
        statusField.textColor = state.meter.tone.panelColor

        primary.title = state.protectionEnabled ? "Pause protection" : "Enable protection"
        primary.symbol = state.protectionEnabled ? "pause.circle" : "play.circle"
        primary.style = state.protectionEnabled ? .quiet : .primary
        primary.isEnabled = state.canToggleProtection
        alarmRow.accessory = .toggle(state.alarmOn)
        alarmRow.subtitle = state.alarmStatus
        alarmRow.toolTip = state.alarmToolTip
        alarmRow.isEnabled = state.actionsEnabled
        previewButton.isEnabled = state.actionsEnabled
        cameraRow.accessory = .value(state.cameraName)
        launchRow.accessory = .toggle(state.launchAtLogin)
        updatesButton.isEnabled = state.canCheckForUpdates
    }

    override func draw(_ dirtyRect: NSRect) {
        PanelTheme.hairline.setFill()
        NSRect(x: 0, y: footerTop, width: bounds.width, height: 1).fill(using: .sourceOver)
    }
}

/// A read-only status line with a symbol, growing with its text.
@MainActor
private final class PanelInfoLine: NSView {
    private let icon = NSImageView(frame: NSRect(x: PanelTheme.rowPadding, y: 8, width: 16, height: 16))
    private let field = makePanelLabel(size: 12, color: PanelTheme.textSecondary, wraps: true)

    override var isFlipped: Bool { true }

    init(symbol: String) {
        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.contentWidth, height: 32))
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon.contentTintColor = PanelTheme.ice
        icon.setAccessibilityElement(false)
        field.frame = NSRect(x: PanelTheme.rowPadding + 24, y: 8,
                             width: PanelTheme.contentWidth - PanelTheme.rowPadding * 2 - 24, height: 16)
        addSubview(icon)
        addSubview(field)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(_ text: String, toolTip help: String?) {
        field.toolTip = help ?? text
        guard field.stringValue != text else { return }
        field.stringValue = text
        field.setFrameSize(NSSize(width: field.frame.width, height: wrappedHeight(of: field)))
        setFrameSize(NSSize(width: frame.width, height: field.frame.height + 16))
    }
}

@MainActor
private final class SettingsPage: NSView {
    var goBack: (() -> Void)?
    private let sensorLine = PanelInfoLine(symbol: "sensor.tag.radiowaves.forward")
    private let powerLine = PanelInfoLine(symbol: "moon.zzz")
    private let tamperRow: PanelRow
    private let testButton: PanelButton
    private var groups: [PanelGroupView] = []
    private static let headerHeight: CGFloat = 44

    override var isFlipped: Bool { true }

    init(sliders: ControlPanelSliders, actions: ControlPanelActions) {
        tamperRow = PanelRow(symbol: "laptopcomputer.slash", title: "Alarm on closed lid or camera loss",
                             accessory: .toggle(true), handler: actions.toggleTamperAlarm)
        tamperRow.toolTip = "Once armed, a closed lid, missing camera frames, or a black/white camera image triggers the alarm after a short grace period. Camera faults can also trigger it."

        let siren = FlippedView(frame: NSRect(x: 0, y: 0, width: PanelTheme.contentWidth, height: 0))
        let noteWidth = PanelTheme.contentWidth - PanelTheme.rowPadding * 2
        let note = makePanelLabel("The siren test temporarily uses maximum built-in speaker volume. Your previous settings return afterward.",
                                  size: 12, color: PanelTheme.textSecondary,
                                  frame: NSRect(x: PanelTheme.rowPadding, y: 10, width: noteWidth, height: 16), wraps: true)
        note.frame.size.height = wrappedHeight(of: note)
        testButton = PanelButton(frame: NSRect(x: 8, y: note.frame.height + 18, width: PanelTheme.contentWidth - 16, height: 30),
                                 symbol: "speaker.wave.3", title: "Test siren and flashing for 3 seconds",
                                 style: .quiet, handler: actions.testAlarm)
        siren.addSubview(note)
        siren.addSubview(testButton)
        siren.frame.size.height = testButton.frame.maxY + 8

        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.width, height: 0))

        let back = PanelButton(frame: NSRect(x: 10, y: 8, width: 28, height: 28), symbol: "chevron.left",
                               title: "", style: .plain) { [weak self] in self?.goBack?() }
        back.setAccessibilityLabel("Back to main panel")
        back.toolTip = "Back"
        addSubview(back)
        addSubview(makePanelLabel("Alarm settings", size: 15, weight: .semibold,
                                  frame: NSRect(x: 44, y: 12, width: PanelTheme.width - 58, height: 20)))

        groups = [
            PanelGroupView(rows: [sensorLine, powerLine, PanelRow(symbol: "waveform.path", title: "Test motion sensor…",
                                                                  handler: actions.testMotionSensor)]),
            PanelGroupView(rows: [sliders.sensitivity, sliders.sirenVolume, sliders.timeToLeave]),
            PanelGroupView(rows: [tamperRow, PanelRow(symbol: "laptopcomputer", title: "Keep awake with the lid closed…",
                                                      handler: actions.prepareLidClosed)]),
            PanelGroupView(rows: [siren])
        ]
        groups.forEach(addSubview)
        stackGroups()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func stackGroups() {
        var y = Self.headerHeight
        for group in groups {
            group.setFrameOrigin(NSPoint(x: PanelTheme.padding, y: y))
            y = group.frame.maxY + PanelTheme.groupSpacing
        }
        setFrameSize(NSSize(width: PanelTheme.width, height: y - PanelTheme.groupSpacing + PanelTheme.padding))
    }

    func update(_ state: ControlPanelState) {
        sensorLine.update(state.sensorStatus, toolTip: state.sensorToolTip)
        powerLine.update(state.powerStatus, toolTip: state.powerStatus)
        groups.first?.stackRows()
        stackGroups()
        tamperRow.accessory = .toggle(state.tamperAlarm)
        testButton.isEnabled = state.actionsEnabled
    }
}
