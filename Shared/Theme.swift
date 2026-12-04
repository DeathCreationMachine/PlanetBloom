import SwiftUI
import UIKit

/// Design tokens (brand tokens.json). Components use these names, never raw values.
enum Theme {
    static let background = dynamic(light: 0xF4F5F8, dark: 0x12141C)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1C1F2A)
    static let border = dynamic(light: 0xD5D8E2, dark: 0x343849)
    static let text = dynamic(light: 0x16181F, dark: 0xF4F5F8)
    static let textMuted = dynamic(light: 0x505361, dark: 0xB4B7C4)
    static let accent = dynamic(light: 0x2C3480, dark: 0xA7AEF0)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x12141C)
    static let danger = dynamic(light: 0xB42318, dark: 0xF97066)
    static let success = dynamic(light: 0x0B5F38, dark: 0x47CD89)

    // The mind map is always a night sky, in both appearances.
    static let sky = rgb(0x12141C)
    static let skyHigh = rgb(0x1C1F2A)
    static let starlight = rgb(0xF4F5F8)
    static let skyMuted = rgb(0xB4B7C4)
    static let link = rgb(0xA7AEF0)

    /// Star colours for subjects (drawn on the night sky).
    static let subjectPalette: [Color] = [
        rgb(0xA7AEF0), rgb(0xF2C46B), rgb(0xF09A8C), rgb(0x8CC8F0),
        rgb(0xD3A7F0), rgb(0x9EE0B4), rgb(0xF0A7C8), rgb(0xE8E3D3)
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
    static let radius: CGFloat = 16
    static let radiusSmall: CGFloat = 10

    private static func rgb(_ hex: UInt32) -> Color { Color(uiColor: uiColor(hex)) }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1)
    }
}
