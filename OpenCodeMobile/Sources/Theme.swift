import SwiftUI
import UIKit

/// Resmi OpenCode iOS uygulamasının temasından alınan renkler.
enum AppTheme {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
    }

    static let canvas = dynamic(light: 0xF8F8F8, dark: 0x121212)
    static let canvasWeak = dynamic(light: 0xEDEDED, dark: 0x191919)
    static let userBubble = dynamic(light: 0xE2E2E2, dark: 0x282727)
    static let surfaceStrong = dynamic(light: 0xD8D8D7, dark: 0x313030)
    static let text = dynamic(light: 0x171717, dark: 0xEDEDED)
    static let bodyText = dynamic(light: 0x262626, dark: 0xD9D9D9)
    static let textWeak = dynamic(light: 0x6F6F6F, dark: 0xA0A0A0)
    static let textTertiary = dynamic(light: 0x9E9E9E, dark: 0x686868)
    static let border = dynamic(light: 0xC1C0C0, dark: 0x4D4C4A)
    static let accent = dynamic(light: 0x1C4DC2, dark: 0xFAB283)
    static let link = dynamic(light: 0x0040DF, dark: 0xCFDFFD)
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
