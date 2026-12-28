import SwiftUI
import UIKit

/// Bellekte tutulan görsel önbelleği: sohbetten çıkıp dönünce görseller
/// yeniden indirilmeden/çözülmeden anında gösterilir.
enum ImageCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 150
        return cache
    }()

    static func image(for key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    static func store(_ image: UIImage, for key: String) {
        cache.setObject(image, forKey: key as NSString)
    }
}

/// Tek görüntüleyici tüm uygulama için: satırlar kendi fullScreenCover'larını
/// açmak yerine buradan ister; böylece aynı görsele tekrar dokunulduğunda da
/// güvenilir şekilde açılır.
final class ImageViewerCenter: ObservableObject {
    static let shared = ImageViewerCenter()

    @Published var isPresented = false
    @Published var image: UIImage?

    func open(_ image: UIImage) {
        let show = {
            self.image = image
            self.isPresented = true
        }
        if Thread.isMainThread {
            show()
        } else {
            DispatchQueue.main.async(execute: show)
        }
    }
}

/// Tam ekran görsel görüntüleyici.
/// Saf SwiftUI: görsel ekrana tam sığar; iki parmakla yakınlaştırma, kaydırma,
/// çift dokunmayla hızlı yakınlaştırma ve yakınlaştırılmamışken aşağı çekerek kapatma desteklenir.
struct ImageViewer: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var dragTranslation: CGFloat = 0
    @State private var showShare = false

    private let maxScale: CGFloat = 8
    private let minScale: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black
            LinearGradient(
                colors: [Color(white: 0.07), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )

            GeometryReader { geo in
                let size = geo.size
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(scale)
                    .offset(x: offset.width, y: offset.height + dragTranslation)
                    .contentShape(Rectangle())
                    .gesture(magnification(in: size).simultaneously(with: drag(in: size)))
                    .onTapGesture(count: 2) {
                        toggleZoom(in: size)
                    }
                    .animation(.easeOut(duration: 0.18), value: dragTranslation)
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    viewerButton(icon: "square.and.arrow.up", label: "Paylaş") {
                        showShare = true
                    }
                    Spacer()
                    viewerButton(icon: "xmark", label: "Kapat") {
                        dismiss()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                Spacer()
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [image])
                .presentationDetents([.medium, .large])
        }
    }

    private func viewerButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6))
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
    }

    private func displayedSize(in container: CGSize) -> CGSize {
        guard image.size.width > 0, image.size.height > 0 else { return container }
        let fit = min(container.width / image.size.width, container.height / image.size.height)
        return CGSize(width: image.size.width * fit, height: image.size.height * fit)
    }

    private func clampedOffset(_ proposed: CGSize, in container: CGSize, for scale: CGFloat) -> CGSize {
        let base = displayedSize(in: container)
        let maxX = max(0, (base.width * scale - container.width) / 2)
        let maxY = max(0, (base.height * scale - container.height) / 2)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }

    private func magnification(in size: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let proposed = min(max(lastScale * value, minScale * 0.6), maxScale)
                scale = proposed
                if scale <= 1 {
                    offset = .zero
                } else {
                    offset = clampedOffset(offset, in: size, for: scale)
                }
            }
            .onEnded { _ in
                if scale < 1.02 {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        scale = 1
                        lastScale = 1
                        offset = .zero
                        lastOffset = .zero
                    }
                } else {
                    scale = min(scale, maxScale)
                    lastScale = scale
                    let clamped = clampedOffset(offset, in: size, for: scale)
                    if clamped != offset {
                        withAnimation(.easeOut(duration: 0.2)) {
                            offset = clamped
                            lastOffset = clamped
                        }
                    } else {
                        lastOffset = offset
                    }
                }
            }
    }

    private func drag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if scale > 1.02 {
                    let proposed = CGSize(
                        width: lastOffset.width + value.translation.width,
                        height: lastOffset.height + value.translation.height
                    )
                    offset = clampedOffset(proposed, in: size, for: scale)
                } else {
                    dragTranslation = max(0, value.translation.height)
                }
            }
            .onEnded { value in
                if scale > 1.02 {
                    lastOffset = offset
                } else if dragTranslation > 120 || value.predictedEndTranslation.height > 240 {
                    dismiss()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        dragTranslation = 0
                    }
                }
            }
    }

    private func toggleZoom(in size: CGSize) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            if scale > 1.05 {
                scale = 1
                lastScale = 1
                offset = .zero
                lastOffset = .zero
                dragTranslation = 0
            } else {
                scale = 2.5
                lastScale = 2.5
                offset = .zero
                lastOffset = .zero
            }
        }
    }
}
