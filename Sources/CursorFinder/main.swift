import AppKit
import Carbon.HIToolbox

// Neon Phantasm palette
let neonYellow = NSColor(srgbRed: 1.0, green: 0.941, blue: 0.122, alpha: 1)
let neonCyan = NSColor(srgbRed: 0, green: 0.961, blue: 1.0, alpha: 1)
let neonMagenta = NSColor(srgbRed: 1.0, green: 0, blue: 0.898, alpha: 1)

/// Draws the overlay for one screen. `cursor` is in view coordinates, nil on screens without the cursor.
final class OverlayView: NSView {
    let cursor: NSPoint?
    let label: String
    var phase: CGFloat = 0 { didSet { needsDisplay = true } }

    init(frame: NSRect, cursor: NSPoint?, label: String) {
        self.cursor = cursor
        self.label = label
        super.init(frame: frame)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        if let c = cursor {
            // yellow border around the screen holding the cursor
            neonYellow.setStroke()
            let border = NSBezierPath(rect: bounds.insetBy(dx: 6, dy: 6))
            border.lineWidth = 12
            border.stroke()
            // pulsing rings converging on the cursor
            for i in 0..<3 {
                let p = (phase + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1)
                let r = 40 + (1 - p) * 260
                let color = (i % 2 == 0 ? neonCyan : neonMagenta).withAlphaComponent(0.3 + 0.7 * p)
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(8)
                ctx.strokeEllipse(in: NSRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
            ctx.setFillColor(neonYellow.cgColor)
            ctx.fillEllipse(in: NSRect(x: c.x - 10, y: c.y - 10, width: 20, height: 20))
        } else {
            NSColor.black.withAlphaComponent(0.75).setFill()
            bounds.fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 48, weight: .bold),
                .foregroundColor: neonCyan,
            ]
            let s = NSAttributedString(string: label, attributes: attrs)
            let size = s.size()
            s.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var windows: [NSWindow] = []
    var timer: Timer?

    func applicationDidFinishLaunching(_ n: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            b.image = NSImage(systemSymbolName: "cursorarrow.rays", accessibilityDescription: "Find cursor")
            b.target = self
            b.action = #selector(clicked)
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        registerHotKey()
        if CommandLine.arguments.contains("--flash") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.flash() }
        }
    }

    @objc func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            menu.addItem(withTitle: "Quit Cursor Finder", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            flash()
        }
    }

    func registerHotKey() {
        // Ctrl+Opt+Cmd+F  (kVK_ANSI_F is a physical key code, i.e. the key labelled F on Dvorak too)
        var ref: EventHotKeyRef?
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            (NSApp.delegate as? AppDelegate)?.flash()
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x43464E44), id: 1)
        RegisterEventHotKey(UInt32(kVK_ANSI_F), UInt32(controlKey | optionKey | cmdKey), id, GetApplicationEventTarget(), 0, &ref)
    }

    func flash() {
        dismiss()
        let mouse = NSEvent.mouseLocation
        for screen in NSScreen.screens {
            let hasCursor = NSMouseInRect(mouse, screen.frame, false)
            let local = NSPoint(x: mouse.x - screen.frame.minX, y: mouse.y - screen.frame.minY)
            let w = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false, screen: screen)
            w.setFrame(screen.frame, display: false)
            w.isOpaque = false
            w.backgroundColor = .clear
            w.level = .screenSaver
            w.ignoresMouseEvents = true
            w.hasShadow = false
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            w.contentView = OverlayView(frame: NSRect(origin: .zero, size: screen.frame.size),
                                        cursor: hasCursor ? local : nil,
                                        label: "Cursor is on \(NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })?.localizedName ?? "another screen")")
            w.orderFrontRegardless()
            windows.append(w)
        }
        let start = Date()
        let duration = 1.8
        timer = Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] t in
            guard let self else { return }
            let elapsed = Date().timeIntervalSince(start)
            if elapsed >= duration { self.dismiss(); return }
            let alpha = elapsed > duration - 0.4 ? CGFloat((duration - elapsed) / 0.4) : 1
            for w in self.windows {
                w.alphaValue = alpha
                (w.contentView as? OverlayView)?.phase = CGFloat((elapsed * 1.2).truncatingRemainder(dividingBy: 1))
            }
        }
    }

    func dismiss() {
        timer?.invalidate()
        timer = nil
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
