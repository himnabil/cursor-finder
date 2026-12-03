import AppKit

/// Draws the overlay for one screen. `cursor` is in view coordinates, nil on screens without the cursor.
final class OverlayView: NSView {
    var cursor: NSPoint? { didSet { needsDisplay = true } }   // updated every frame so the rings follow the pointer
    var label: String { didSet { needsDisplay = true } }
    let settings = FlashSettings.current
    var phase: CGFloat = 0 { didSet { needsDisplay = true } }

    init(frame: NSRect, cursor: NSPoint?, label: String) {
        self.cursor = cursor
        self.label = label
        super.init(frame: frame)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let s = settings
        if let c = cursor {
            if s.borderOn {
                NSColor(hex: s.borderColor).setStroke()
                let border = NSBezierPath(rect: bounds.insetBy(dx: s.borderWidth / 2, dy: s.borderWidth / 2))
                border.lineWidth = s.borderWidth
                border.stroke()
            }
            let n = max(s.ringCount, 0)
            let minR = 40.0, maxR = max(s.ringRadius, minR + 1)
            for i in 0..<n {
                let p = (phase + CGFloat(i) / CGFloat(n)).truncatingRemainder(dividingBy: 1)
                let t = s.converge ? 1 - p : p            // 0 = at the cursor, 1 = max radius
                let r = minR + t * (maxR - minR)
                let color = NSColor(hex: i % 2 == 0 ? s.ring1Color : s.ring2Color).withAlphaComponent(0.3 + 0.7 * (1 - t))
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(s.ringWidth)
                ctx.strokeEllipse(in: NSRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
            if s.dotOn {
                ctx.setFillColor(NSColor(hex: s.dotColor).cgColor)
                ctx.fillEllipse(in: NSRect(x: c.x - s.dotSize / 2, y: c.y - s.dotSize / 2, width: s.dotSize, height: s.dotSize))
            }
        } else {
            if s.dimOn {
                NSColor.black.withAlphaComponent(s.dimOpacity).setFill()
                bounds.fill()
            }
            if s.labelOn {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 48, weight: .bold),
                    .foregroundColor: NSColor(hex: s.labelColor),
                ]
                let text = NSAttributedString(string: label, attributes: attrs)
                let size = text.size()
                text.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
            }
        }
    }
}
