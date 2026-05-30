import AppKit

/// A 20×20pt icon showing usage as a liquid fill rising from the bottom.
/// Rendering order per TODO.md spec:
///   1. Rounded rect border stroke
///   2. Color fill clipped to rounded rect — height proportional to utilization
///   3. SVG icon as top layer — always fully visible
final class UsageIndicatorView: NSView {

    static let size = CGSize(width: 20, height: 20)
    private let cornerRadius: CGFloat = 4

    // MARK: - Public

    var utilization: Double = 0 {
        didSet {
            guard oldValue != utilization else { return }
            needsDisplay = true
            display()
        }
    }

    var symbolImage: NSImage? {
        didSet {
            symbolImage?.isTemplate = false
            needsDisplay = true
        }
    }

    // MARK: - Init

    override init(frame: NSRect) {
        super.init(frame: NSRect(origin: frame.origin, size: Self.size))
        // Layer-backing ensures needsDisplay = true propagates correctly in the
        // NSStatusBarButton subview hierarchy; without it redraws are silently dropped.
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize { Self.size }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)

        // 1. Border
        NSColor.labelColor.withAlphaComponent(0.5).setStroke()
        path.lineWidth = 1
        path.stroke()

        // 2. Fill — height proportional to utilization, clipped to rounded rect
        //    Thresholds per spec:
        //      0 %:      transparent
        //      1–69 %:   green, opacity 0.1→0.5 proportionally
        //      70–100 %: red,   opacity 0.5→0.75 proportionally
        ctx.saveGState()
        path.setClip()
        fillColor(for: utilization).setFill()
        NSRect(x: 0, y: 0, width: rect.width, height: rect.height * CGFloat(utilization) / 100).fill()
        ctx.restoreGState()

        // 3. Icon — always fully visible on top of fill.
        //    Uses transparency layer + destinationIn to correctly tint the template image;
        //    NSImage.draw with sourceOver ignores the CGContext fill colour for template images.
        if let image = symbolImage {
            let drawRect = rect.insetBy(dx: 2, dy: 2)
            ctx.saveGState()
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            NSColor.labelColor.setFill()
            drawRect.fill()
            image.draw(in: drawRect, from: .zero, operation: .destinationIn, fraction: 1, respectFlipped: true, hints: nil)
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }
    }

    // MARK: - Fill colour

    private func fillColor(for utilization: Double) -> NSColor {
        switch utilization {
        case ..<1:   return .clear
        case 1..<70: return NSColor.systemGreen.withAlphaComponent(0.5)
        default:     return NSColor.systemRed.withAlphaComponent(0.5)
        }
    }
}
