import AppKit

/// Semantic color of a status, so meaning is consistent across the app.
public enum DashboardTone: Sendable {
    case good, balanced, caution, alert, inactive

    public var color: NSColor {
        switch self {
        case .good: .systemGreen
        case .balanced: .systemBlue
        case .caution: .systemOrange
        case .alert: .systemRed
        case .inactive: .tertiaryLabelColor
        }
    }
}

/// What a setting slider shows for its current value.
public struct SettingReading: Equatable {
    public let valueText: String
    public let tierName: String
    public let tone: DashboardTone
    public let detail: String
    public let technicalDetail: String?

    public init(valueText: String, tierName: String, tone: DashboardTone, detail: String, technicalDetail: String? = nil) {
        self.valueText = valueText
        self.tierName = tierName
        self.tone = tone
        self.detail = detail
        self.technicalDetail = technicalDetail
    }
}

/// What the live head-direction meter shows.
public struct AttentionMeterReading: Equatable, Sendable {
    public let statusText: String
    public let tone: DashboardTone
    /// Pose relative to the look-away limit (1 is the limit); nil when no pose is available.
    public let ratio: Double?
    /// Fraction of the eye stage behind frosted glass; a reading without a usable face covers it all.
    public let coverage: Double
    public let detail: String
    public let technicalDetail: String?

    public init(statusText: String, tone: DashboardTone, ratio: Double?, detail: String, technicalDetail: String? = nil,
                coverage: Double? = nil) {
        self.statusText = statusText
        self.tone = tone
        self.ratio = ratio
        self.coverage = coverage ?? ratio.map(AttentionMeterScale.fillFraction(for:)) ?? 1
        self.detail = detail
        self.technicalDetail = technicalDetail
    }
}

public enum AttentionMeterScale {
    /// The meter's full width represents 150% of the look-away limit.
    public static let maximumRatio = 1.5

    public static func fillFraction(for ratio: Double) -> Double {
        guard ratio.isFinite else { return 0 }
        return min(max(ratio / maximumRatio, 0), 1)
    }

    public static func tone(forRatio ratio: Double, recoveryFraction: Double) -> DashboardTone {
        if ratio <= recoveryFraction { return .good }
        if ratio <= 1 { return .caution }
        return .alert
    }
}

// MARK: - Views

/// A titled slider with a live value, end labels and a one-line explanation.
@MainActor
public final class SettingSliderView: NSView {
    private let describe: @MainActor (Double) -> SettingReading
    private let onChange: @MainActor (Double) -> Void
    private let slider = NSSlider()
    private let settingHint: String
    private let valueField: NSTextField
    private let detailField: NSTextField

    public override var isFlipped: Bool { true }

    public init(title: String, leftLabel: String, rightLabel: String, accessibilityLabel: String,
                toolTip: String, value: Double,
                describe: @escaping @MainActor (Double) -> SettingReading,
                onChange: @escaping @MainActor (Double) -> Void) {
        self.describe = describe
        self.onChange = onChange
        self.settingHint = toolTip
        let inset = PanelTheme.rowPadding
        let width = PanelTheme.contentWidth
        let contentWidth = width - inset * 2
        valueField = makePanelLabel(size: 12, weight: .medium,
                                    frame: textFrame(x: 130, y: 8, width: width - 130 - inset, height: 16), alignment: .right)
        valueField.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        detailField = makePanelLabel(size: 11, color: PanelTheme.textSecondary,
                                     frame: textFrame(x: inset, y: 62, width: contentWidth, height: 15))
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 84))

        addSubview(makePanelLabel(title, weight: .medium, frame: textFrame(x: inset, y: 7, width: 130 - inset, height: 17)))
        addSubview(valueField)
        slider.cell = PanelSliderCell()
        slider.minValue = 0
        slider.maxValue = 1
        slider.doubleValue = value
        slider.frame = NSRect(x: inset, y: 26, width: contentWidth, height: 20)
        slider.target = self
        slider.action = #selector(sliderChanged(_:))
        slider.isContinuous = true
        slider.setAccessibilityLabel(accessibilityLabel)
        slider.toolTip = toolTip
        addSubview(slider)
        addSubview(makePanelLabel(leftLabel, size: 11, color: PanelTheme.textSecondary,
                                  frame: textFrame(x: inset, y: 46, width: contentWidth / 2, height: 15)))
        addSubview(makePanelLabel(rightLabel, size: 11, color: PanelTheme.textSecondary,
                                  frame: textFrame(x: width / 2, y: 46, width: contentWidth / 2, height: 15),
                                  alignment: .right))
        addSubview(detailField)
        refresh(for: value)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func sliderChanged(_ sender: NSSlider) {
        refresh(for: sender.doubleValue)
        onChange(sender.doubleValue)
    }

    private func refresh(for value: Double) {
        let reading = describe(value)
        valueField.stringValue = [reading.valueText, reading.tierName].filter { !$0.isEmpty }.joined(separator: " · ")
        detailField.stringValue = reading.detail
        slider.toolTip = [settingHint, reading.technicalDetail].compactMap { $0 }.joined(separator: "\n")
        slider.setAccessibilityValueDescription([reading.valueText, reading.tierName].filter { !$0.isEmpty }.joined(separator: ", "))
    }
}
