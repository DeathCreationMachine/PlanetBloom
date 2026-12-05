import SwiftUI
import UIKit

/// Design tokens v2 ("little planets, living gardens"; see brand/design-v2.md).
/// Components use these names, never raw values.
enum Theme {
    // Daylight UI on lavender paper; deep twilight in dark mode.
    static let background = dynamic(light: 0xF6F4FF, dark: 0x141225)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1F1C36)
    static let border = dynamic(light: 0xE6E1F7, dark: 0x34305A)
    static let text = dynamic(light: 0x1E1A3A, dark: 0xF4F1FF)
    static let textMuted = dynamic(light: 0x5B5677, dark: 0xB9B3D9)
    static let accent = dynamic(light: 0x5B3FD9, dark: 0xA996FF)
    static let accentEnd = dynamic(light: 0x9A3FD9, dark: 0xE0A3FF)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x141225)
    static let danger = dynamic(light: 0xC2362B, dark: 0xFF8A80)
    static let success = dynamic(light: 0x187A4A, dark: 0x5DD69A)
    /// Rewards (coins, harvest): warm coral and gold. Not used for body text.
    static let reward = rgb(0xFF7A59)
    static let coin = rgb(0xF5B700)
    static let onCoin = rgb(0x3A2A00)

    // The space stage: a bright twilight, never black, in both appearances.
    static let stageTop = rgb(0x2B1B6B)
    static let stageMid = rgb(0x5B3FD9)
    static let stageBottom = rgb(0xFF8FB1)
    static let sky = rgb(0x2B1B6B)
    static let skyHigh = rgb(0x4A2FB8)
    static let starlight = rgb(0xFFFFFF)
    static let skyMuted = rgb(0xE3DCFF)
    static let link = rgb(0xFFD36E)

    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accentEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var stageGradient: LinearGradient {
        LinearGradient(colors: [stageTop, stageMid, stageBottom], startPoint: .top, endPoint: .bottom)
    }

    /// Subject colours: bright and harmonious, used for dots and chart bars (never for text).
    static let subjectPalette: [Color] = [
        rgb(0x7B61FF), rgb(0xFF7A59), rgb(0x2EC4A0), rgb(0x3AA0FF),
        rgb(0xFFB020), rgb(0xFF5FA2), rgb(0x6CC24A), rgb(0xB07CFF)
    ]

    static func subjectColor(_ index: Int) -> Color {
        subjectPalette[((index % subjectPalette.count) + subjectPalette.count) % subjectPalette.count]
    }

    // Spacing and shape
    static let spaceXS: CGFloat = 4
    static let spaceS: CGFloat = 8
    static let spaceM: CGFloat = 12
    static let spaceL: CGFloat = 16
    static let spaceXL: CGFloat = 24
    static let radius: CGFloat = 22
    static let radiusSmall: CGFloat = 14

    static func rgb(_ hex: UInt32) -> Color { Color(uiColor: uiColor(hex)) }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1)
    }
}
