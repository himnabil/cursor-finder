import AppKit
import Carbon.HIToolbox

// MARK: - Hotkey settings

struct HotKeySetting {
    var code: Int
    var mods: Int       // Carbon modifier mask
    var label: String   // e.g. "⌃⌥⌘F"

    static let fallback = HotKeySetting(code: kVK_ANSI_F, mods: controlKey | optionKey | cmdKey, label: "⌃⌥⌘F")

    static func load() -> HotKeySetting {
        let d = UserDefaults.standard
        guard d.object(forKey: "hotKeyCode") != nil, let label = d.string(forKey: "hotKeyLabel") else { return fallback }
        return HotKeySetting(code: d.integer(forKey: "hotKeyCode"), mods: d.integer(forKey: "hotKeyMods"), label: label)
    }

    func save() {
        let d = UserDefaults.standard
        d.set(code, forKey: "hotKeyCode")
        d.set(mods, forKey: "hotKeyMods")
        d.set(label, forKey: "hotKeyLabel")
    }

    static func reset() {
        for k in ["hotKeyCode", "hotKeyMods", "hotKeyLabel"] { UserDefaults.standard.removeObject(forKey: k) }
    }
}

func carbonMods(_ f: NSEvent.ModifierFlags) -> Int {
    var m = 0
    if f.contains(.control) { m |= controlKey }
    if f.contains(.option) { m |= optionKey }
    if f.contains(.shift) { m |= shiftKey }
    if f.contains(.command) { m |= cmdKey }
    return m
}

func keyLabel(_ e: NSEvent) -> String {
    let special: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ]
    if let s = special[Int(e.keyCode)] { return s }
    // charactersIgnoringModifiers follows the active layout (so Dvorak letters show correctly)
    return (e.charactersIgnoringModifiers ?? "Key \(e.keyCode)").uppercased()
}

func modsLabel(_ f: NSEvent.ModifierFlags) -> String {
    (f.contains(.control) ? "⌃" : "") + (f.contains(.option) ? "⌥" : "")
        + (f.contains(.shift) ? "⇧" : "") + (f.contains(.command) ? "⌘" : "")
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var windows: [NSWindow] = []
    var timer: Timer?
    var hotKey = HotKeySetting.load()
    var hotKeyRef: EventHotKeyRef?
    var recorderPanel: NSPanel?
    var recorderMonitor: Any?

    func applicationDidFinishLaunching(_ n: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            b.image = NSImage(systemSymbolName: "cursorarrow.rays", accessibilityDescription: "Find cursor")
            b.target = self
            b.action = #selector(clicked)
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        installHotKeyHandler()
        applyHotKey()
        if CommandLine.arguments.contains("--settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.openSettings() }
        }
        if CommandLine.arguments.contains("--flash") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.flash() }
        }
    }

    @objc func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            func item(_ title: String, _ action: Selector?, _ key: String = "") -> NSMenuItem {
                let i = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
                i.target = self
                return i
            }
            _ = item("Find Cursor", #selector(flashFromMenu))
            menu.addItem(.separator())
            let current = item("Hotkey: \(hotKey.label)", nil)
            current.isEnabled = false
            _ = item("Change Hotkey…", #selector(changeHotKey))
            _ = item("Reset Hotkey to Default", #selector(resetHotKey))
            menu.addItem(.separator())
            _ = item("Settings…", #selector(openSettings), ",")
            menu.addItem(.separator())
            let quit = menu.addItem(withTitle: "Quit Cursor Finder", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            quit.target = NSApp
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            flash()
        }
    }

    @objc func flashFromMenu() {
        // let the menu finish closing first
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.flash() }
    }

    func installHotKeyHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            (NSApp.delegate as? AppDelegate)?.flash()
            return noErr
        }, 1, &spec, nil, nil)
    }

    /// (Re)register the current hotkey. Codes are physical key positions, so the label comes from the active layout.
    func applyHotKey() {
        if let r = hotKeyRef { UnregisterEventHotKey(r); hotKeyRef = nil }
        let id = EventHotKeyID(signature: OSType(0x43464E44), id: 1)
        RegisterEventHotKey(UInt32(hotKey.code), UInt32(hotKey.mods), id, GetApplicationEventTarget(), 0, &hotKeyRef)
        statusItem?.button?.toolTip = "Cursor Finder (\(hotKey.label))"
    }

    @objc func openSettings() {
        SettingsWindowController.shared.onPreview = { [weak self] in self?.flash() }
        SettingsWindowController.shared.show()
    }

    @objc func resetHotKey() {
        HotKeySetting.reset()
        hotKey = .fallback
        applyHotKey()
    }

    @objc func changeHotKey() {
        guard recorderPanel == nil else { return }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 110),
                            styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "Change Hotkey"
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        let text = NSTextField(wrappingLabelWithString: "Press the new shortcut (use at least one of ⌃ ⌥ ⌘).\nEsc to cancel.")
        text.alignment = .center
        text.frame = NSRect(x: 20, y: 30, width: 320, height: 50)
        panel.contentView?.addSubview(text)
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        recorderPanel = panel

        recorderMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self else { return e }
            if e.keyCode == UInt16(kVK_Escape) { self.endRecording(); return nil }
            let flags = e.modifierFlags.intersection([.control, .option, .command, .shift])
            guard !flags.isDisjoint(with: [.control, .option, .command]) else { NSSound.beep(); return nil }
            self.hotKey = HotKeySetting(code: Int(e.keyCode), mods: carbonMods(flags), label: modsLabel(flags) + keyLabel(e))
            self.hotKey.save()
            self.applyHotKey()
            self.endRecording()
            return nil
        }
    }

    func endRecording() {
        if let m = recorderMonitor { NSEvent.removeMonitor(m); recorderMonitor = nil }
        recorderPanel?.orderOut(nil)
        recorderPanel = nil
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
        let duration = FlashSettings.current.duration
        let speed = FlashSettings.current.speed
        timer = Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] t in
            guard let self else { return }
            let elapsed = Date().timeIntervalSince(start)
            if elapsed >= duration { self.dismiss(); return }
            let alpha = elapsed > duration - 0.4 ? CGFloat((duration - elapsed) / 0.4) : 1
            // follow the pointer, including when it moves to another screen
            let mouse = NSEvent.mouseLocation
            let screenName = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })?.localizedName ?? "another screen"
            for w in self.windows {
                w.alphaValue = alpha
                if let v = w.contentView as? OverlayView {
                    v.cursor = NSMouseInRect(mouse, w.frame, false)
                        ? NSPoint(x: mouse.x - w.frame.minX, y: mouse.y - w.frame.minY) : nil
                    v.label = "Cursor is on \(screenName)"
                }
                (w.contentView as? OverlayView)?.phase = CGFloat((elapsed * speed).truncatingRemainder(dividingBy: 1))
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
