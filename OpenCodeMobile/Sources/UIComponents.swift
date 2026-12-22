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

    private var shortTitle: String {
        guard title.count > 30 else { return title }
        return String(title.prefix(28)) + "…"
    }

    private var shortSubtitle: String? {
        guard let subtitle, subtitle.count > 22 else { return subtitle }
        return String(subtitle.prefix(12)) + "…" + String(subtitle.suffix(8))
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(shortTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.text)
                .lineLimit(1)
            if let shortSubtitle, !shortSubtitle.isEmpty {
                Text(shortSubtitle)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textWeak)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: 210)
        .background(AppTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.6), lineWidth: 0.5))
    }
}
