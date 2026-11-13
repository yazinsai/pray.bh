import PrayerCore
import SwiftUI
import AppKit

/// Palette lifted from the pray.bh icon: deep Gulf navy and burnished gold.
enum Theme {
    static let gold = Color(hex: 0xE9C887)
    static let goldBright = Color(hex: 0xF7E3B0)
    static let goldDeep = Color(hex: 0xC2914A)
    static let navy = Color(hex: 0x0C2C3E)
    static let navyDeep = Color(hex: 0x061823)

    /// Gold that keeps contrast on a light material.
    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? gold : Color(hex: 0x9A6B22)
    }

    static let goldNS = NSColor(hex: 0xE9C887)
    static let navyNS = NSColor(hex: 0x0C2C3E)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

enum PrayerSymbol {
    static func name(for prayer: Prayer) -> String {
        switch prayer {
        case .fajr: return "sun.horizon"
        case .shurooq: return "sunrise"
        case .dhuhr: return "sun.max"
        case .asr: return "sun.min"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars"
        }
    }
}

