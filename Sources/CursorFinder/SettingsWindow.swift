import AppKit

/// Holds a closure so it can be an NSControl target.
final class ControlAction: NSObject {
    let run: (NSControl) -> Void
    init(_ run: @escaping (NSControl) -> Void) { self.run = run }
    @objc func fire(_ sender: NSControl) { run(sender) }
}

final class SettingsWindowController: NSObject {
    static let shared = SettingsWindowController()

    var onPreview: () -> Void = {}
    private var window: NSWindow?
    private var actions: [ControlAction] = []   // keeps targets alive

    func show() {
        let w = window ?? makeWindow()
        window = w
        rebuild()
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 400),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "Cursor Finder Settings"
        w.isReleasedWhenClosed = false
        w.center()
        return w
    }

    // MARK: - control builders

    private func bind(_ control: NSControl, _ fn: @escaping (NSControl) -> Void) {
        let a = ControlAction(fn)
        actions.append(a)
        control.target = a
        control.action = #selector(ControlAction.fire(_:))
    }

    private func label(_ s: String) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.alignment = .right
        return l
    }

    private func colorRow(_ title: String, _ get: (FlashSettings) -> String, _ set: @escaping (inout FlashSettings, String) -> Void) -> [NSView] {
        let well = NSColorWell(style: .minimal)
        well.color = NSColor(hex: get(FlashSettings.current))
        well.translatesAutoresizingMaskIntoConstraints = false
        well.widthAnchor.constraint(equalToConstant: 48).isActive = true
        well.heightAnchor.constraint(equalToConstant: 24).isActive = true
        bind(well) { c in
            let hex = (c as! NSColorWell).color.hexString
            FlashSettings.update { set(&$0, hex) }
        }
        return [label(title), well]
    }

    private func sliderRow(_ title: String, _ range: ClosedRange<Double>, format: String,
                           _ get: (FlashSettings) -> Double, _ set: @escaping (inout FlashSettings, Double) -> Void) -> [NSView] {
        let value = NSTextField(labelWithString: String(format: format, get(FlashSettings.current)))
        value.widthAnchor.constraint(equalToConstant: 48).isActive = true
        let slider = NSSlider(value: get(FlashSettings.current), minValue: range.lowerBound, maxValue: range.upperBound, target: nil, action: nil)
        slider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        bind(slider) { c in
            let v = (c as! NSSlider).doubleValue
            value.stringValue = String(format: format, v)
            FlashSettings.update { set(&$0, v) }
        }
        let stack = NSStackView(views: [slider, value])
        stack.spacing = 8
        return [label(title), stack]
    }

    private func checkRow(_ title: String, _ get: (FlashSettings) -> Bool, _ set: @escaping (inout FlashSettings, Bool) -> Void) -> [NSView] {
        let box = NSButton(checkboxWithTitle: title, target: nil, action: nil)
        box.state = get(FlashSettings.current) ? .on : .off
        bind(box) { c in
            let on = (c as! NSButton).state == .on
            FlashSettings.update { set(&$0, on) }
        }
        return [NSView(), box]
    }

    private func directionRow() -> [NSView] {
        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItems(withTitles: ["Converge on cursor", "Expand from cursor"])
        popup.selectItem(at: FlashSettings.current.converge ? 0 : 1)
        bind(popup) { c in
            let converge = (c as! NSPopUpButton).indexOfSelectedItem == 0
            FlashSettings.update { $0.converge = converge }
        }
        return [label("Direction"), popup]
    }

    // MARK: - layout

    private func rebuild() {
        actions.removeAll()
        var rows: [[NSView]] = []
        var headers: [Int] = []
        func header(_ t: String) {
            let h = NSTextField(labelWithString: t)
            h.font = .boldSystemFont(ofSize: 12)
            h.textColor = .secondaryLabelColor
            headers.append(rows.count)
            rows.append([h, NSView()])
        }

        header("COLORS")
        rows.append(colorRow("Screen border", { $0.borderColor }, { $0.borderColor = $1 }))
        rows.append(colorRow("Ring A", { $0.ring1Color }, { $0.ring1Color = $1 }))
        rows.append(colorRow("Ring B", { $0.ring2Color }, { $0.ring2Color = $1 }))
        rows.append(colorRow("Center dot", { $0.dotColor }, { $0.dotColor = $1 }))
        rows.append(colorRow("Screen label", { $0.labelColor }, { $0.labelColor = $1 }))

        header("RINGS")
        rows.append(sliderRow("Count", 1...6, format: "%.0f", { Double($0.ringCount) }, { $0.ringCount = Int($1.rounded()) }))
        rows.append(sliderRow("Max radius", 100...600, format: "%.0f px", { $0.ringRadius }, { $0.ringRadius = $1 }))
        rows.append(sliderRow("Line width", 2...20, format: "%.0f px", { $0.ringWidth }, { $0.ringWidth = $1 }))
        rows.append(sliderRow("Speed", 0.3...3, format: "%.1f/s", { $0.speed }, { $0.speed = $1 }))
        rows.append(directionRow())

        header("BORDER & DOT")
        rows.append(checkRow("Show screen border", { $0.borderOn }, { $0.borderOn = $1 }))
        rows.append(sliderRow("Border width", 2...30, format: "%.0f px", { $0.borderWidth }, { $0.borderWidth = $1 }))
        rows.append(checkRow("Show center dot", { $0.dotOn }, { $0.dotOn = $1 }))
        rows.append(sliderRow("Dot size", 6...60, format: "%.0f px", { $0.dotSize }, { $0.dotSize = $1 }))

        header("TIMING & OTHER SCREENS")
        rows.append(sliderRow("Duration", 0.5...5, format: "%.1f s", { $0.duration }, { $0.duration = $1 }))
        rows.append(checkRow("Dim other screens", { $0.dimOn }, { $0.dimOn = $1 }))
        rows.append(sliderRow("Dim opacity", 0...1, format: "%.0f%%", { $0.dimOpacity * 100 }, { $0.dimOpacity = $1 / 100 }))
        rows.append(checkRow("Show \"Cursor is on …\" label", { $0.labelOn }, { $0.labelOn = $1 }))

        let preview = NSButton(title: "Preview", target: nil, action: nil)
        bind(preview) { [weak self] _ in self?.onPreview() }
        let reset = NSButton(title: "Reset to Defaults", target: nil, action: nil)
        bind(reset) { [weak self] _ in
            FlashSettings.reset()
            self?.rebuild()
        }
        let buttons = NSStackView(views: [preview, reset])
        buttons.spacing = 10
        rows.append([NSView(), buttons])

        let grid = NSGridView(views: rows)
        grid.rowSpacing = 8
        grid.columnSpacing = 12
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .leading
        for i in headers { grid.row(at: i).mergeCells(in: NSRange(location: 0, length: 2)) }
        for i in headers where i > 0 { grid.row(at: i).topPadding = 8 }
        grid.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: container.topAnchor, constant: 20),
            grid.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -20),
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 24),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -24),
        ])
        window?.contentView = container
        window?.setContentSize(container.fittingSize)
    }
}
