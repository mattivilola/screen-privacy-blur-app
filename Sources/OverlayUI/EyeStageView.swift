import AppKit
import CoreImage

/// Where the eye and the frosted pane sit on a stage of a given size.
struct EyeStageGeometry {
    /// A sliver of glass is always parked at the edge, so the identity reads even when paused.
    static let minimumCoverage = 0.06
    let size: CGSize

    /// The eye spans the middle third, so the glass covers it completely exactly at the look-away limit.
    var eyeRect: CGRect {
        let width = size.width / 3
        let height = width * 0.565
        return CGRect(x: width, y: (size.height - height) / 2, width: width, height: height)
    }

    func glassEdge(coverage: Double) -> CGFloat {
        size.width * (1 - CGFloat(max(Self.minimumCoverage, coverage)))
    }

    /// Where the pane's edge is when the head is at `ratio` of the limit.
    func tickX(ratio: Double) -> CGFloat {
        size.width * (1 - CGFloat(AttentionMeterScale.fillFraction(for: ratio)))
    }
}

/// The live head-direction meter: a frosted pane slides across the eye as the head turns away.
@MainActor
public final class EyeStageView: NSView {
    public enum Mood: Equatable, Sendable { case paused, watching, alarm }

    static let height: CGFloat = 112
    private let recoveryFraction: Double
    private var current: AttentionMeterReading?
    private var mood = Mood.paused
    private var blurred: (color: NSColor, scale: CGFloat, image: CGImage)?
    private static let imageContext = CIContext()
    /// Room around the eye so its blur fades out instead of being cut off.
    private static let blurPadding: CGFloat = 24

    @objc dynamic var coverageShown: CGFloat = 1 { didSet { needsDisplay = true } }

    public override class func defaultAnimation(forKey key: NSAnimatablePropertyKey) -> Any? {
        guard key == "coverageShown" else { return super.defaultAnimation(forKey: key) }
        let animation = CABasicAnimation()
        animation.duration = 0.22
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        return animation
    }

    init(recoveryFraction: Double) {
        self.recoveryFraction = recoveryFraction
        super.init(frame: NSRect(x: 0, y: 0, width: PanelTheme.width, height: Self.height))
        setAccessibilityElement(true)
        setAccessibilityRole(.levelIndicator)
        setAccessibilityLabel("Live head direction")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(_ reading: AttentionMeterReading, mood newMood: Mood) {
        if newMood != mood { mood = newMood; needsDisplay = true }
        guard reading != current else { return }
        let summary = "\(reading.statusText). \(reading.detail)"
        if summary != current.map({ "\($0.statusText). \($0.detail)" }) { setAccessibilityValue(summary) }
        let help = [reading.statusText, reading.detail, reading.technicalDetail].compactMap { $0 }.joined(separator: "\n")
        if help != toolTip { toolTip = help }
        current = reading
        needsDisplay = true
        move(to: CGFloat(reading.coverage))
    }

    private func move(to coverage: CGFloat) {
        guard coverage != coverageShown else { return }
        if window?.isVisible == true, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
           abs(coverage - coverageShown) >= 0.005 {
            animator().coverageShown = coverage
        } else {
            coverageShown = coverage
        }
    }

    private var eyeColor: NSColor {
        switch mood {
        case .paused: PanelTheme.eyePaused
        case .watching: PanelTheme.iceBright
        case .alarm: DashboardTone.alert.panelColor
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let geometry = EyeStageGeometry(size: bounds.size)
        let background = NSGradient(starting: PanelTheme.stageTop, ending: PanelTheme.base)
        background?.draw(in: bounds, angle: -90)

        context.saveGState()
        if mood == .watching {
            context.setShadow(offset: .zero, blur: 14, color: PanelTheme.ice.withAlphaComponent(0.35).cgColor)
        }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        Self.drawEye(in: geometry.eyeRect, color: eyeColor)
        context.endTransparencyLayer()
        context.restoreGState()

        // A fully covered stage has no left edge to show, so the pane starts beyond the bounds.
        let covered = coverageShown >= 1
        let edge = covered ? -12 : geometry.glassEdge(coverage: Double(coverageShown))
        // Extends past the right edge so only the left corners are rounded.
        let pane = NSBezierPath(roundedRect: NSRect(x: edge, y: 0, width: bounds.width - edge + 12,
                                                    height: bounds.height - 8), xRadius: 6, yRadius: 6)
        context.saveGState()
        pane.addClip()
        background?.draw(in: bounds, angle: -90)
        if let image = blurredEye(size: geometry.eyeRect.size) {
            context.draw(image, in: geometry.eyeRect.insetBy(dx: -Self.blurPadding, dy: -Self.blurPadding))
        }
        NSGradient(starting: NSColor.white.withAlphaComponent(0.16), ending: NSColor.white.withAlphaComponent(0.07))?
            .draw(in: bounds, angle: -90)
        if !covered { drawPaneEdge(at: edge) }
        context.restoreGState()

        if current?.ratio != nil { drawTicks(geometry) }
    }

    /// The pane's leading line, in the live reading's colour, with a soft highlight behind it.
    private func drawPaneEdge(at edge: CGFloat) {
        NSGradient(starting: NSColor.white.withAlphaComponent(0.14), ending: NSColor.white.withAlphaComponent(0))?
            .draw(in: NSRect(x: edge, y: 0, width: 10, height: bounds.height - 8), angle: 0)
        let color = current?.ratio == nil ? PanelTheme.iceBright.withAlphaComponent(0.75)
            : current?.tone.panelColor ?? PanelTheme.iceBright
        color.setFill()
        NSRect(x: edge, y: 0, width: 1.5, height: bounds.height - 8).fill(using: .sourceOver)
    }

    private func drawTicks(_ geometry: EyeStageGeometry) {
        let limit = geometry.tickX(ratio: 1)
        PanelTheme.textPrimary.setFill()
        NSRect(x: limit - 0.5, y: 0, width: 1, height: 7).fill()
        // Left of its tick, so the pane's edge never runs through it on the way to the limit.
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10), .foregroundColor: PanelTheme.textSecondary]
        let label = "Limit" as NSString
        label.draw(at: NSPoint(x: limit - 4 - label.size(withAttributes: attributes).width, y: 1),
                   withAttributes: attributes)
        PanelTheme.textPrimary.withAlphaComponent(0.45).setFill()
        NSRect(x: geometry.tickX(ratio: recoveryFraction) - 0.5, y: 0, width: 1, height: 7).fill(using: .sourceOver)
    }

    /// The icon's eye: an almond with a ring-shaped iris, a pupil and a catchlight.
    private static func drawEye(in rect: CGRect, color: NSColor) {
        let w = rect.width, h = rect.height
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: rect.minX + x * w, y: rect.minY + y * h) }
        let almond = NSBezierPath()
        almond.move(to: point(0, 0.5))
        almond.curve(to: point(1, 0.5), controlPoint1: point(0.27, 1.167), controlPoint2: point(0.73, 1.167))
        almond.curve(to: point(0, 0.5), controlPoint1: point(0.73, -0.167), controlPoint2: point(0.27, -0.167))
        almond.close()
        func circle(_ radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> NSBezierPath {
            NSBezierPath(ovalIn: NSRect(x: rect.midX + (x - radius) * w, y: rect.midY + (y - radius) * w,
                                        width: radius * w * 2, height: radius * w * 2))
        }
        func fill(_ path: NSBezierPath, except hole: NSBezierPath) {
            NSGraphicsContext.saveGraphicsState()
            let outside = NSBezierPath(rect: rect.insetBy(dx: -w, dy: -w))
            outside.append(hole)
            outside.windingRule = .evenOdd
            outside.addClip()
            path.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        color.setFill()
        fill(almond, except: circle(0.212))
        fill(circle(0.115), except: circle(0.042, x: -0.055, y: 0.05))
    }

    /// Blurred once per colour and backing scale, never per frame.
    private func blurredEye(size: CGSize) -> CGImage? {
        let scale = window?.backingScaleFactor ?? 2
        if let blurred, blurred.color == eyeColor, blurred.scale == scale { return blurred.image }
        let padded = CGSize(width: size.width + Self.blurPadding * 2, height: size.height + Self.blurPadding * 2)
        guard let bitmap = CGContext(data: nil, width: Int((padded.width * scale).rounded()),
                                     height: Int((padded.height * scale).rounded()), bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        bitmap.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmap, flipped: false)
        Self.drawEye(in: CGRect(origin: CGPoint(x: Self.blurPadding, y: Self.blurPadding), size: size), color: eyeColor)
        NSGraphicsContext.restoreGraphicsState()
        guard let sharp = bitmap.makeImage() else { return nil }
        let input = CIImage(cgImage: sharp)
        guard let image = Self.imageContext.createCGImage(input.applyingGaussianBlur(sigma: 5 * scale),
                                                          from: input.extent) else { return nil }
        blurred = (eyeColor, scale, image)
        return image
    }
}
