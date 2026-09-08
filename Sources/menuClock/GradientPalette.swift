// SPDX-License-Identifier: GPL-2.0
import SwiftUI
import menuClockCore

extension GradientPreset {
    var colors: [Color] {
        switch self {
        case .blueIndigo: return [Color(hex: "#3B82F6"), Color(hex: "#6366F1")]
        case .orangePink: return [Color(hex: "#F97316"), Color(hex: "#EC4899")]
        case .greenTeal: return [Color(hex: "#10B981"), Color(hex: "#14B8A6")]
        }
    }
}

extension Color {
    /// Parses "#RRGGBB"; falls back to blue on malformed input.
    init(hex: String) {
        var value: UInt64 = 0
        let sanitized = hex.trimmingCharacters(in: .alphanumerics.inverted)
        Scanner(string: sanitized).scanHexInt64(&value)
        if sanitized.count == 6 {
            self.init(
                red: Double((value >> 16) & 0xFF) / 255,
                green: Double((value >> 8) & 0xFF) / 255,
                blue: Double(value & 0xFF) / 255
            )
        } else {
            self.init(.sRGB, red: 0.23, green: 0.51, blue: 0.96)
        }
    }

    /// "#RRGGBB" in sRGB; red-ish fallback when conversion fails.
    var hexString: String {
        guard let nsColor = NSColor(self).usingColorSpace(.sRGB) else {
            return "#FF0000"
        }
        return String(
            format: "#%02X%02X%02X",
            Int(round(nsColor.redComponent * 255)),
            Int(round(nsColor.greenComponent * 255)),
            Int(round(nsColor.blueComponent * 255))
        )
    }

    /// Perceived brightness (Rec. 601), 0 = black, 1 = white.
    var luminance: Double {
        guard let nsColor = NSColor(self).usingColorSpace(.sRGB) else { return 0 }
        return 0.299 * Double(nsColor.redComponent)
            + 0.587 * Double(nsColor.greenComponent)
            + 0.114 * Double(nsColor.blueComponent)
    }
}
