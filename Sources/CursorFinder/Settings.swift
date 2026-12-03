import AppKit

extension NSColor {
    /// "#RRGGBB" -> sRGB color (falls back to white on bad input).
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        if s.count != 6 { s = "FFFFFF" }
        let v = UInt32(s, radix: 16) ?? 0xFFFFFF
        self.init(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    var hexString: String {
        let c = usingColorSpace(.sRGB) ?? self
        return String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()),
                      Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
    }
}

/// Look and behavior of the flash. Defaults are the Neon Phantasm look.
struct FlashSettings: Codable, Equatable {
    // colors
    var borderColor = "#FFF01F"
    var ring1Color = "#00F5FF"
    var ring2Color = "#FF00E5"
    var dotColor = "#FFF01F"
    var labelColor = "#00F5FF"
    // rings
    var ringCount = 3
    var ringRadius = 300.0   // max radius, px
    var ringWidth = 8.0
    var speed = 1.2          // cycles per second
    var converge = true      // false = rings expand outward
    // border
    var borderOn = true
    var borderWidth = 12.0
    // dot
    var dotOn = true
    var dotSize = 20.0
    // timing
    var duration = 1.8
    // other screens
    var dimOn = true
    var dimOpacity = 0.75
    var labelOn = true

    private static let key = "flashSettings"

    static var current: FlashSettings = load()

    static func load() -> FlashSettings {
        // Overlay the stored values on the defaults so settings added in later versions still load.
        guard let stored = UserDefaults.standard.data(forKey: key),
              let storedObj = try? JSONSerialization.jsonObject(with: stored) as? [String: Any],
              let defaultData = try? JSONEncoder().encode(FlashSettings()),
              var merged = try? JSONSerialization.jsonObject(with: defaultData) as? [String: Any]
        else { return FlashSettings() }
        merged.merge(storedObj) { _, new in new }
        guard let data = try? JSONSerialization.data(withJSONObject: merged),
              let s = try? JSONDecoder().decode(FlashSettings.self, from: data) else { return FlashSettings() }
        return s
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: key)
        current = FlashSettings()
    }

    /// Mutate the live settings and persist them.
    static func update(_ change: (inout FlashSettings) -> Void) {
        change(&current)
        current.save()
    }
}
