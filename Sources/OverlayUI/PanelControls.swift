import AppKit

/// Reports press highlighting to the control, which draws itself.
private final class PanelButtonCell: NSButtonCell {
    override func highlight(_ flag: Bool, withFrame cellFrame: NSRect, in controlView: NSView) {
        isHighlighted = flag
        controlView.needsDisplay = true
    }
}

/// Hover, press, disabled, focus and keyboard behaviour shared by every panel control.
@MainActor
public class PanelControl: NSButton {
    private let handler: @MainActor () -> Void
    private(set) var isHovered = false { didSet { if isHovered != oldValue { needsDisplay = true } } }
    var isPressed: Bool { cell?.isHighlighted == true }

    public override class var cellClass: AnyClass? { get { PanelButtonCell.self } set {} }
    public override var isFlipped: Bool { true }
    public override var isEnabled: Bool {
        didSet { alphaValue = isEnabled ? 1 : 0.45; needsDisplay = true }
    }

    init(frame: NSRect, title: String, handler: @escaping @MainActor () -> Void) {
        self.handler = handler
        super.init(frame: frame)
        self.title = title
        isBordered = false
        focusRingType = .exterior
        target = self
        action = #selector(clicked)
        // The control, not its cell, is the one accessibility element.
        cell?.setAccessibilityElement(false)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func clicked() { handler() }

    /// Re-reads the pointer, for after a tracking loop that delivered no enter or exit events.
    func refreshHover() {
        isHovered = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil)) } ?? false
    }

    public override func mouseEntered(with event: NSEvent) { isHovered = true }
    public override func mouseExited(with event: NSEvent) { isHovered = false }
    public override func viewDidHide() { super.viewDidHide(); isHovered = false }
    public override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); isHovered = false }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    public override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    public override func accessibilityPerformPress() -> Bool {
        guard isEnabled else { return false }
        performClick(nil)
        return true
    }
    public override var focusRingMaskBounds: NSRect { bounds }
    public override func drawFocusRingMask() { shape.fill() }

    var shape: NSBezierPath {
        NSBezierPath(roundedRect: bounds, xRadius: PanelTheme.controlRadius, yRadius: PanelTheme.controlRadius)
    }

    static func symbolImage(_ name: String, size: CGFloat, color: NSColor) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
            .applying(.init(paletteColors: [color]))
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
    }

    /// Draws an SF Symbol in one colour, centred on `center`.
    func drawSymbol(_ name: String, center: NSPoint, size: CGFloat, color: NSColor) {
        guard let image = Self.symbolImage(name, size: size, color: color) else { return }
        let rect = NSRect(x: (center.x - image.size.width / 2).rounded(), y: (center.y - image.size.height / 2).rounded(),
                          width: image.size.width, height: image.size.height)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    static func attributes(size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        return [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph]
    }

    func drawText(_ text: String, in rect: NSRect, attributes: [NSAttributedString.Key: Any]) {
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                                attributes: attributes)
    }
}

/// A whole-row control inside a panel group: symbol, title, optional subtitle and a trailing accessory.
@MainActor
public final class PanelRow: PanelControl {
    public enum Accessory: Equatable {
        case none, chevron
        case toggle(Bool)
        /// The current choice of a pop-up menu.
        case value(String)
    }

    static let height: CGFloat = 32
    static let subtitleHeight: CGFloat = 56

    private let symbol: String
    var accessory: Accessory {
        didSet { if accessory != oldValue { needsDisplay = true; updateAccessibilityValue() } }
    }
    /// Rows created with a subtitle reserve two lines for it, so the panel never jumps.
    var subtitle: String? {
        didSet { if subtitle != oldValue { needsDisplay = true; setAccessibilityHelp(subtitle) } }
    }

    init(symbol: String, title: String, subtitle: String? = nil, accessory: Accessory = .none,
         handler: @escaping @MainActor () -> Void) {
        self.symbol = symbol
        self.accessory = accessory
        self.subtitle = subtitle
        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.contentWidth,
                                 height: subtitle == nil ? Self.height : Self.subtitleHeight),
                   title: title, handler: handler)
        setAccessibilityHelp(subtitle)
        switch accessory {
        case .toggle:
            setAccessibilityRole(.checkBox)
            setAccessibilitySubrole(.switch)
        case .value:
            setAccessibilityRole(.popUpButton)
        case .none, .chevron:
            break
        }
        updateAccessibilityValue()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func updateAccessibilityValue() {
        switch accessory {
        case let .toggle(on): setAccessibilityValue(NSNumber(value: on))
        case let .value(value): setAccessibilityValue(value)
        case .none, .chevron: break
        }
    }

    override var shape: NSBezierPath {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 2), xRadius: PanelTheme.controlRadius,
                     yRadius: PanelTheme.controlRadius)
    }

    public override func draw(_ dirtyRect: NSRect) {
        if isEnabled, isPressed || isHovered {
            (isPressed ? PanelTheme.surfacePressed : PanelTheme.surfaceHover).setFill()
            shape.fill()
        }
        let titleY = subtitle == nil ? (bounds.height - 16) / 2 : 7
        drawSymbol(symbol, center: NSPoint(x: PanelTheme.rowPadding + 8, y: titleY + 8), size: 13, color: PanelTheme.ice)
        let textX = PanelTheme.rowPadding + 26
        let trailing = bounds.width - PanelTheme.rowPadding
        var textEnd = trailing

        switch accessory {
        case .none:
            break
        case .chevron:
            drawSymbol("chevron.right", center: NSPoint(x: trailing - 4, y: bounds.midY), size: 11,
                       color: PanelTheme.textSecondary)
            textEnd -= 16
        case let .toggle(on):
            drawSwitch(on: on, frame: NSRect(x: trailing - 34, y: titleY - 2, width: 34, height: 20))
            textEnd -= 42
        case let .value(value):
            drawSymbol("chevron.up.chevron.down", center: NSPoint(x: trailing - 5, y: bounds.midY), size: 10,
                       color: PanelTheme.textSecondary)
            let attributes = Self.attributes(size: 12, color: PanelTheme.textSecondary)
            let available = trailing - 16 - textX - ceil((title as NSString).size(
                withAttributes: Self.attributes(size: 13, color: PanelTheme.textPrimary)).width) - 12
            let width = max(0, min(available, ceil((value as NSString).size(withAttributes: attributes).width)))
            drawText(value, in: NSRect(x: trailing - 16 - width, y: titleY + 1, width: width, height: 15),
                     attributes: attributes)
            textEnd -= 16 + width + 8
        }

        drawText(title, in: NSRect(x: textX, y: titleY, width: textEnd - textX, height: 17),
                 attributes: Self.attributes(size: 13, weight: .medium, color: PanelTheme.textPrimary))
        if let subtitle {
            drawText(subtitle, in: NSRect(x: textX, y: titleY + 19, width: trailing - textX, height: 28),
                     attributes: Self.attributes(size: 11, color: PanelTheme.textSecondary))
        }
    }

    /// Drawn rather than NSSwitch, so it never depends on the system accent or key-window state.
    private func drawSwitch(on: Bool, frame: NSRect) {
        (on ? PanelTheme.ice : PanelTheme.trackEmpty).setFill()
        NSBezierPath(roundedRect: frame, xRadius: frame.height / 2, yRadius: frame.height / 2).fill()
        let knob = NSRect(x: on ? frame.maxX - 18 : frame.minX + 2, y: frame.minY + 2, width: 16, height: 16)
        (on ? PanelTheme.onIce : PanelTheme.textSecondary).setFill()
        NSBezierPath(ovalIn: knob).fill()
    }
}

/// A push button: the ice call to action, a quiet bordered button, or a borderless footer item.
@MainActor
public final class PanelButton: PanelControl {
    public enum Style: Equatable { case primary, quiet, plain }

    var style: Style { didSet { if style != oldValue { needsDisplay = true } } }
    var symbol: String { didSet { if symbol != oldValue { needsDisplay = true } } }
    /// Shown at the trailing edge with reduced emphasis.
    private let shortcut: String?

    init(frame: NSRect, symbol: String, title: String, style: Style, shortcut: String? = nil,
         handler: @escaping @MainActor () -> Void) {
        self.symbol = symbol
        self.style = style
        self.shortcut = shortcut
        super.init(frame: frame, title: title, handler: handler)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override var title: String {
        didSet { if title != oldValue { needsDisplay = true; setAccessibilityLabel(title) } }
    }

    private var titleAttributes: [NSAttributedString.Key: Any] {
        let color: NSColor = style == .primary ? PanelTheme.onIce
            : (style == .plain ? PanelTheme.textSecondary : PanelTheme.textPrimary)
        // Quiet buttons sit two to a row, so their longest titles need the smaller size.
        let size: CGFloat = shortcut != nil ? 13 : (style == .quiet ? 11.25 : 12)
        return Self.attributes(size: size, weight: shortcut != nil ? .semibold : .medium, color: color)
    }

    private var symbolSize: CGFloat { shortcut != nil ? 14 : (style == .quiet ? 11 : 12) }
    private var symbolWidth: CGFloat {
        ceil(Self.symbolImage(symbol, size: symbolSize, color: PanelTheme.textPrimary)?.size.width ?? 0)
    }
    /// From the symbol's leading edge to the title.
    private var titleOffset: CGFloat { symbolWidth + (style == .quiet ? 4 : 6) }

    /// Width of the symbol and title together, so callers can size buttons to their content.
    var contentFittingWidth: CGFloat {
        title.isEmpty ? symbolWidth : titleOffset + ceil((title as NSString).size(withAttributes: titleAttributes).width)
    }

    public override func draw(_ dirtyRect: NSRect) {
        let active = isEnabled && (isPressed || isHovered)
        switch style {
        case .primary:
            (isEnabled && isPressed ? PanelTheme.ice.blended(withFraction: 0.18, of: PanelTheme.base) ?? PanelTheme.ice
                : (active ? PanelTheme.iceBright : PanelTheme.ice)).setFill()
            shape.fill()
        case .quiet:
            (active ? (isPressed ? PanelTheme.surfacePressed : PanelTheme.surfaceHover) : PanelTheme.surface).setFill()
            shape.fill()
            PanelTheme.hairlineStrong.setStroke()
            let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                                      xRadius: PanelTheme.controlRadius, yRadius: PanelTheme.controlRadius)
            border.stroke()
        case .plain:
            if active {
                (isPressed ? PanelTheme.surfacePressed : PanelTheme.surfaceHover).setFill()
                shape.fill()
            }
        }

        let attributes = titleAttributes
        let color = attributes[.foregroundColor] as? NSColor ?? PanelTheme.textPrimary
        let textSize = (title as NSString).size(withAttributes: attributes)
        let x = ((bounds.width - contentFittingWidth) / 2).rounded()
        drawSymbol(symbol, center: NSPoint(x: x + symbolWidth / 2, y: bounds.midY), size: symbolSize, color: color)
        if !title.isEmpty {
            drawText(title, in: NSRect(x: x + titleOffset, y: (bounds.height - ceil(textSize.height)) / 2,
                                       width: bounds.width - x - titleOffset, height: ceil(textSize.height)),
                     attributes: attributes)
        }
        if let shortcut {
            let attributes = Self.attributes(size: 12, color: color.withAlphaComponent(0.65))
            let size = (shortcut as NSString).size(withAttributes: attributes)
            drawText(shortcut, in: NSRect(x: bounds.width - PanelTheme.rowPadding - ceil(size.width),
                                          y: (bounds.height - ceil(size.height)) / 2,
                                          width: ceil(size.width), height: ceil(size.height)),
                     attributes: attributes)
        }
    }
}

/// A rounded surface that stacks rows with hairlines between them.
@MainActor
final class PanelGroupView: NSView {
    private let rows: [NSView]
    override var isFlipped: Bool { true }

    init(rows: [NSView]) {
        self.rows = rows
        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.contentWidth, height: 0))
        rows.forEach(addSubview)
        stackRows()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Call after a row changed its height.
    func stackRows() {
        var y: CGFloat = 0
        for row in rows {
            row.setFrameOrigin(NSPoint(x: 0, y: y))
            y += row.frame.height + 1
        }
        setFrameSize(NSSize(width: frame.width, height: max(0, y - 1)))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        PanelTheme.surface.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: PanelTheme.groupRadius, yRadius: PanelTheme.groupRadius).fill()
        PanelTheme.hairline.setFill()
        for row in rows.dropLast() {
            NSRect(x: PanelTheme.rowPadding, y: row.frame.maxY, width: bounds.width - PanelTheme.rowPadding * 2,
                   height: 1).fill(using: .sourceOver)
        }
    }
}

/// Slim track with an ice fill and a soft round knob.
final class PanelSliderCell: NSSliderCell {
    override var knobThickness: CGFloat { 16 }

    /// The system insets the bar differently between contexts; the panel aligns it with its labels.
    override func barRect(flipped: Bool) -> NSRect {
        guard let bounds = controlView?.bounds else { return super.barRect(flipped: flipped) }
        return NSRect(x: bounds.minX, y: bounds.midY - 2, width: bounds.width, height: 4)
    }

    override func knobRect(flipped: Bool) -> NSRect {
        let bar = barRect(flipped: flipped)
        let fraction = CGFloat((doubleValue - minValue) / (maxValue - minValue))
        return NSRect(x: bar.minX + (bar.width - 16) * fraction, y: bar.midY - 8, width: 16, height: 16)
    }

    override func drawBar(inside rect: NSRect, flipped: Bool) {
        MainActor.assumeIsolated {
            let track = NSRect(x: rect.minX, y: rect.midY - 2, width: rect.width, height: 4)
            PanelTheme.trackEmpty.setFill()
            NSBezierPath(roundedRect: track, xRadius: 2, yRadius: 2).fill()
            let filled = NSRect(x: track.minX, y: track.minY, width: knobRect(flipped: flipped).midX - track.minX,
                                height: track.height)
            PanelTheme.ice.setFill()
            NSBezierPath(roundedRect: filled, xRadius: 2, yRadius: 2).fill()
        }
    }

    override func drawKnob(_ knobRect: NSRect) {
        MainActor.assumeIsolated {
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
            shadow.shadowBlurRadius = 3
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            shadow.set()
            PanelTheme.iceBright.setFill()
            NSBezierPath(ovalIn: knobRect.insetBy(dx: 1, dy: 1)).fill()
            NSGraphicsContext.restoreGraphicsState()
            PanelTheme.iceBright.withAlphaComponent(0.35).setStroke()
            NSBezierPath(ovalIn: knobRect.insetBy(dx: 0.5, dy: 0.5)).stroke()
        }
    }
}
