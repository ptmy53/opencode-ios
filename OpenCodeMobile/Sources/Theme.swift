import SwiftUI
import UIKit

/// OpenCode mobil teması: sıcak/soğuk dengeli, katmanlı yüzeyler ve yumuşak vurgu renkleri.
enum AppTheme {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
    }

    // MARK: Arka plan ve yüzeyler
    static let canvas = dynamic(light: 0xF4F4F7, dark: 0x09090B)
    static let canvasWeak = dynamic(light: 0xECECF2, dark: 0x131316)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x16161A)
    static let surfaceElevated = dynamic(light: 0xFFFFFF, dark: 0x1C1C21)
    static let surfaceStrong = dynamic(light: 0xDADAE2, dark: 0x28282F)
    static let codeBackground = dynamic(light: 0xF2F3F7, dark: 0x0E0E11)

    // MARK: Metin
    static let text = dynamic(light: 0x111114, dark: 0xF6F6F8)
    static let bodyText = dynamic(light: 0x24242A, dark: 0xE7E7EC)
    static let textWeak = dynamic(light: 0x5F5F6A, dark: 0x9E9EA8)
    static let textTertiary = dynamic(light: 0x92929E, dark: 0x686873)

    // MARK: Çizgiler
    static let border = dynamic(light: 0xD4D4DD, dark: 0x2E2E36)
    static let hairline = dynamic(light: 0xE4E4EB, dark: 0x23232A)

    // MARK: Marka renkleri
    static let accent = dynamic(light: 0x1C4DC2, dark: 0xFAB283)
    static let accentSecondary = dynamic(light: 0x4B78F3, dark: 0xF58B63)
    static let accentSoft = dynamic(light: 0xE8EEFC, dark: 0x2B211B)
    static let link = dynamic(light: 0x0040DF, dark: 0xCFDFFD)
    static let blue = dynamic(light: 0x0A84FF, dark: 0x3B9EFF)
    static let selected = dynamic(light: 0x1C4DC2, dark: 0xFAB283)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x1B1209)

    // MARK: Mesaj balonları
    static let userBubble = dynamic(light: 0xE2E2EA, dark: 0x2A2A30)
    static let userBubbleStart = dynamic(light: 0x2557DA, dark: 0xFAB58B)
    static let userBubbleEnd = dynamic(light: 0x1A3EA8, dark: 0xF08B5E)
    static let assistantBubble = dynamic(light: 0xFFFFFF, dark: 0x17171C)

    // MARK: Durum renkleri
    static let success = dynamic(light: 0x168A52, dark: 0x4ADE80)
    static let successSoft = dynamic(light: 0xE4F6EC, dark: 0x11261A)
    static let warning = dynamic(light: 0xB45309, dark: 0xFBBF24)
    static let warningSoft = dynamic(light: 0xFDF1DF, dark: 0x2B2112)
    static let danger = dynamic(light: 0xC62828, dark: 0xF87171)
    static let dangerSoft = dynamic(light: 0xFBE9E9, dark: 0x2C1616)

    // MARK: Gradyanlar
    static var accentFill: LinearGradient {
        LinearGradient(
            colors: [accent, accentSecondary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var userBubbleFill: LinearGradient {
        LinearGradient(
            colors: [userBubbleStart, userBubbleEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var assistantBubbleFill: LinearGradient {
        LinearGradient(
            colors: [assistantBubble, assistantBubble.opacity(0.92)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: Gölge
    static let shadow = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.48)
            : UIColor.black.withAlphaComponent(0.09)
    })

    static let softShadow = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.32)
            : UIColor.black.withAlphaComponent(0.05)
    })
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
