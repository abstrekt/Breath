import AppKit
import QuartzCore

/// The menu bar icon: a thin ring with a dot inside, drawn with Core Animation layers.
/// The static icon has a mid-size dot. In menu bar mode the dot grows and shrinks with the breath.
///
/// Why layers, not `button.image`: swapping the button's image ~30 times a second made the menu bar
/// item flicker (each swap re-renders the whole status item). Here only the dot layer
/// changes (its path is redrawn), with implicit animations off.
final class StatusIconView: NSView {
    static let side: CGFloat = 18
    private let ring = CAShapeLayer()
    private let dot = CAShapeLayer()
    private let ringInset: CGFloat = 1.5
    private let minDot: CGFloat = 3
    private let staticDot: CGFloat = 7
    private var maxDot: CGFloat { Self.side - 2 * ringInset - 3 }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(ring)
        layer?.addSublayer(dot)
        ring.fillColor = nil
        ring.lineWidth = 1.4
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // Clicks go to the status item button underneath.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        let box = CGRect(x: (bounds.width - Self.side) / 2, y: (bounds.height - Self.side) / 2,
                         width: Self.side, height: Self.side)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.frame = box
        ring.path = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
            .insetBy(dx: ringInset, dy: ringInset), transform: nil)
        dot.frame = box
        CATransaction.commit()
        updateColors()
        setScale(currentScale)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    /// Menu bar text color for the current light/dark menu bar.
    private func updateColors() {
        var color = NSColor.labelColor.cgColor
        effectiveAppearance.performAsCurrentDrawingAppearance { color = NSColor.labelColor.cgColor }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.strokeColor = color
        dot.fillColor = color
        CATransaction.commit()
    }

    private var currentScale: Double?

    /// scale: 0 (smallest dot) ... 1 (dot fills the ring). nil = the static icon.
    func setScale(_ scale: Double?) {
        currentScale = scale
        let d = scale.map { minDot + (maxDot - minDot) * CGFloat($0) } ?? staticDot
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dot.path = CGPath(ellipseIn: CGRect(x: (Self.side - d) / 2, y: (Self.side - d) / 2, width: d, height: d),
                          transform: nil)
        CATransaction.commit()
    }

    /// The icon as an image (debug snapshots only), rendered from the layers at 2x on mid-gray (the icon is white on a dark menu bar).
    func snapshotImage() -> NSImage? {
        guard let layer else { return nil }
        let w = Int(bounds.width * 2), h = Int(bounds.height * 2)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(gray: 0.5, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.scaleBy(x: 2, y: 2)
        layer.render(in: ctx)
        return ctx.makeImage().map { NSImage(cgImage: $0, size: bounds.size) }
    }
}
