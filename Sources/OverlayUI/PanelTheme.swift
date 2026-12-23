import AppKit

/// The control panel's own dark slate and frosted-glass identity, taken from the app icon.
/// The panel is always dark, so these are fixed colours rather than system semantics.
@MainActor
public enum PanelTheme {
    public static let width: CGFloat = 352
    static let padding: CGFloat = 14
    public static let contentWidth = width - padding * 2
    static let groupRadius: CGFloat = 10
    static let controlRadius: CGFloat = 7
    static let rowPadding: CGFloat = 12
    static let groupSpacing: CGFloat = 10
    /// NSTextField draws its text this far inside its frame.
    static let labelBleed: CGFloat = 2

    static let base = rgb(0x131B27)
    static let stageTop = rgb(0x22303F)
    static let surface = rgb(0x1B2634)
    static let surfaceHover = rgb(0x243244)
    static let surfacePressed = rgb(0x18222F)
    static let textPrimary = rgb(0xF1F6FB)
    static var textSecondary: NSColor { rgb(increaseContrast ? 0xD5E0EB : 0xA3B4C6) }
    static var hairline: NSColor { rgb(0xBFD8F2, alpha: increaseContrast ? 0.45 : 0.12) }
    static var hairlineStrong: NSColor { rgb(0xBFD8F2, alpha: increaseContrast ? 0.7 : 0.24) }
    static let ice = rgb(0xB5D3F2)
    static let iceBright = rgb(0xDCEBFA)
    static let onIce = rgb(0x132033)
    static let trackEmpty = rgb(0x2C3A4B)
    static let eyePaused = rgb(0x66788D)

    private static var increaseContrast: Bool { NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }

    static func rgb(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

extension DashboardTone {
    /// Status colour on the dark control panel; `color` stays for normal system windows.
    @MainActor var panelColor: NSColor {
        switch self {
        case .good: PanelTheme.rgb(0x86DCC6)
        case .balanced: PanelTheme.ice
        case .caution: PanelTheme.rgb(0xF3BC6B)
        case .alert: PanelTheme.rgb(0xFF8175)
        case .inactive: PanelTheme.rgb(0x8596A9)
        }
    }
}

/// A single-line label; `wraps` lets it flow onto more lines inside its frame. `color` defaults to
/// `textPrimary` in the body: Swift 6.1 crashes on main-actor default arguments in property initializers.
@MainActor
func makePanelLabel(_ text: String = "", size: CGFloat = 13, weight: NSFont.Weight = .regular,
                    color: NSColor? = nil, frame: NSRect = .zero,
                    alignment: NSTextAlignment = .left, wraps: Bool = false) -> NSTextField {
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = color ?? PanelTheme.textPrimary
    field.alignment = alignment
    field.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
    field.maximumNumberOfLines = wraps ? 0 : 1
    field.cell?.wraps = wraps
    field.cell?.isScrollable = false
    field.cell?.truncatesLastVisibleLine = true
    field.allowsDefaultTighteningForTruncation = true
    field.frame = frame
    return field
}

/// The frame whose visible text edges land exactly on those of `rect`.
@MainActor
func textFrame(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> NSRect {
    NSRect(x: x - PanelTheme.labelBleed, y: y, width: width + PanelTheme.labelBleed * 2, height: height)
}

/// Height the label's text needs at the label's current width.
@MainActor
func wrappedHeight(of field: NSTextField) -> CGFloat {
    ceil(field.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: field.frame.width, height: 1000)).height ?? 0)
}
