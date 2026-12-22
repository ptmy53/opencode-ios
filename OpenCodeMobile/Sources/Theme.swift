import SwiftUI
import UIKit

/// Resmi OpenCode iOS uygulamasının temasından alınan renkler.
enum AppTheme {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
    }

    static let canvas = dynamic(light: 0xF8F8F8, dark: 0x0B0B0C)
    static let canvasWeak = dynamic(light: 0xEDEDED, dark: 0x151517)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1A1A1D)
    static let surfaceStrong = dynamic(light: 0xD8D8D7, dark: 0x242428)
    static let userBubble = dynamic(light: 0xE2E2E2, dark: 0x2A2A2E)
    static let assistantBubble = dynamic(light: 0xFFFFFF, dark: 0x1D1D20)
    static let text = dynamic(light: 0x171717, dark: 0xF5F5F7)
    static let bodyText = dynamic(light: 0x262626, dark: 0xE4E4E7)
    static let textWeak = dynamic(light: 0x6F6F6F, dark: 0x9A9A9F)
    static let textTertiary = dynamic(light: 0x9E9E9E, dark: 0x6E6E73)
    static let border = dynamic(light: 0xC1C0C0, dark: 0x2E2E33)
    static let accent = dynamic(light: 0x1C4DC2, dark: 0xFAB283)
    static let link = dynamic(light: 0x0040DF, dark: 0xCFDFFD)
    static let blue = dynamic(light: 0x0A84FF, dark: 0x3B9EFF)
    static let selected = dynamic(light: 0x1C4DC2, dark: 0xFAB283)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x171717)
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
