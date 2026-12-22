import SwiftUI

/// Görseldeki gibi koyu, yuvarlak, minimal yüzeyler için ortak stiller.
enum UIStyle {
    static let corner: CGFloat = 22
    static let pillCorner: CGFloat = 26
}

/// Kapsayıcı içindeki düğmelerde varsayılan mavi vurguyu engeller.
struct NoTintModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.foregroundStyle(AppTheme.text)
    }
}

extension View {
    func plainButton() -> some View {
        buttonStyle(.plain).tint(AppTheme.text)
    }

    func glassPill() -> some View {
        self
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.45), lineWidth: 0.5))
    }
}

/// Üstte ortada yüzen oturum başlığı: başlık + altında küçük dizin adı (görseldeki gibi).
struct SessionTitlePill: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.text)
                .lineLimit(1)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textWeak)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .frame(maxWidth: 230)
        .background(AppTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.6), lineWidth: 0.5))
    }
}
