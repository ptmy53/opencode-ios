import SwiftUI
import UIKit

/// Ortak ölçüler.
enum UIStyle {
    static let corner: CGFloat = 22
    static let cardCorner: CGFloat = 20
    static let pillCorner: CGFloat = 26
    static let fieldCorner: CGFloat = 14
}

/// Uygulamanın her ekranında kullanılan yumuşak gradyanlı arka plan.
struct AppBackground: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                AppTheme.canvas
                RadialGradient(
                    colors: [AppTheme.accent.opacity(0.18), AppTheme.accent.opacity(0.0)],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: max(proxy.size.width, 320) * 1.1
                )
                RadialGradient(
                    colors: [AppTheme.blue.opacity(0.10), AppTheme.blue.opacity(0.0)],
                    center: .bottomLeading,
                    startRadius: 0,
                    endRadius: max(proxy.size.width, 320) * 1.2
                )
            }
        }
        .ignoresSafeArea()
    }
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

    /// Yükseltilmiş kart yüzeyi: ince çerçeve ve yumuşak gölge.
    func cardSurface(cornerRadius: CGFloat = UIStyle.cardCorner, elevated: Bool = false) -> some View {
        self
            .background(
                (elevated ? AppTheme.surfaceElevated : AppTheme.surface),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.7)
            )
            .shadow(color: elevated ? AppTheme.shadow : AppTheme.softShadow, radius: elevated ? 18 : 10, x: 0, y: elevated ? 8 : 4)
    }
}

// MARK: - Düğme stilleri

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var fullWidth = true
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        let corner: CGFloat = compact ? 12 : 16
        return configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
            .foregroundStyle(AppTheme.onAccent)
            .padding(.horizontal, compact ? 8 : 18)
            .padding(.vertical, compact ? 8 : 14)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(AppTheme.accentFill, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
            )
            .shadow(
                color: AppTheme.accent.opacity(configuration.isPressed ? 0.12 : 0.28),
                radius: compact ? 6 : 12,
                x: 0,
                y: compact ? 3 : 6
            )
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var fullWidth = true
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        let corner: CGFloat = compact ? 12 : 16
        return configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
            .foregroundStyle(AppTheme.text)
            .padding(.horizontal, compact ? 8 : 18)
            .padding(.vertical, compact ? 8 : 14)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(AppTheme.border.opacity(0.75), lineWidth: 0.8)
            )
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct DestructiveButtonStyle: ButtonStyle {
    var fullWidth = true
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        let corner: CGFloat = compact ? 12 : 16
        return configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
            .foregroundStyle(AppTheme.danger)
            .padding(.horizontal, compact ? 8 : 18)
            .padding(.vertical, compact ? 8 : 14)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(AppTheme.dangerSoft, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(AppTheme.danger.opacity(0.25), lineWidth: 0.8)
            )
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Küçük parçalar

/// Yumuşak renkli arka plan üzerinde ikon rozeti.
struct IconBadge: View {
    let icon: String
    var tint: Color = AppTheme.accent
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                LinearGradient(
                    colors: [tint.opacity(0.24), tint.opacity(0.10)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                    .strokeBorder(tint.opacity(0.22), lineWidth: 0.6)
            )
    }
}

/// Yuvarlak cam/ikon düğmesi.
struct RoundIconButton: View {
    let icon: String
    var size: CGFloat = 38
    var tint: Color = AppTheme.text
    var fill: Color = AppTheme.canvasWeak
    var accessibilityLabel: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(fill, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(accessibilityLabel ?? icon)
    }
}

/// Yazıyor / düşünüyor animasyonu.
struct TypingDots: View {
    @State private var animating = false
    var color: Color = AppTheme.textWeak

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(color)
                    .frame(width: 5, height: 5)
                    .scaleEffect(animating ? 1.0 : 0.55)
                    .opacity(animating ? 1 : 0.35)
                    .animation(
                        .easeInOut(duration: 0.55)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.16),
                        value: animating
                    )
            }
        }
        .onAppear { animating = true }
        .accessibilityHidden(true)
    }
}

/// Ses kaydı sırasında hareket eden dalga çubuğu.
struct WaveformView: View {
    var tint: Color = AppTheme.accent
    var barCount = 14

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<barCount, id: \.self) { index in
                    let wave = (sin(time * 6.5 + Double(index) * 0.75) + 1) / 2
                    Capsule()
                        .fill(tint)
                        .frame(width: 3, height: 6 + CGFloat(wave) * 16)
                        .opacity(0.45 + wave * 0.55)
                }
            }
            .frame(height: 24)
        }
        .accessibilityHidden(true)
    }
}

/// Küçük başlık etiketi (ör. "BUGÜN", "SUNUCULAR").
struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.1)
                .foregroundStyle(AppTheme.textTertiary)
            Spacer(minLength: 8)
            if let trailing, !trailing.isEmpty {
                Text(trailing)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
    }
}

/// Etiketli bilgi kutusu: ikon + başlık + açıklama.
struct InfoNote: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(icon: icon, tint: AppTheme.accent, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.text)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textWeak)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Üstte ortada yüzen oturum başlığı: başlık + altında küçük dizin adı.
struct SessionTitlePill: View {
    let title: String
    var subtitle: String?
    var isActive: Bool = false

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
            HStack(spacing: 5) {
                if isActive {
                    PulsingDot(color: AppTheme.success, size: 6)
                }
                Text(shortTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.text)
                    .lineLimit(1)
            }
            if let shortSubtitle, !shortSubtitle.isEmpty {
                Text(shortSubtitle)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textWeak)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .frame(maxWidth: 220)
        .background(AppTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.7))
        .shadow(color: AppTheme.softShadow, radius: 8, x: 0, y: 3)
    }
}

/// Nabız gibi büyüyüp küçülen durum noktası.
struct PulsingDot: View {
    var color: Color = AppTheme.success
    var size: CGFloat = 8
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.35))
                .frame(width: size * 2.1, height: size * 2.1)
                .scaleEffect(pulse ? 1.0 : 0.6)
                .opacity(pulse ? 0.0 : 0.9)
                .animation(.easeOut(duration: 1.4).repeatForever(autoreverses: false), value: pulse)
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size * 2.1, height: size * 2.1)
        .onAppear { pulse = true }
        .accessibilityHidden(true)
    }
}

// MARK: - Dokunsal geri bildirim

@MainActor
enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
