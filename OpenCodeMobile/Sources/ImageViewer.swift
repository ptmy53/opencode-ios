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
/// Saf SwiftUI: görsel ekrana tam sığar; iki parmakla yakınlaştırma, kaydırma
/// ve çift dokunmayla hızlı yakınlaştırma desteklenir. Yakınlaştırma bırakınca
/// sıfırlanmaz, durum SwiftUI tarafında tutulur.
struct ImageViewer: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let maxScale: CGFloat = 8

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(scale)
                    .offset(offset)
                    .contentShape(Rectangle())
                    .gesture(magnification.simultaneously(with: drag))
                    .onTapGesture(count: 2) { toggleZoom() }
            }
            .ignoresSafeArea()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .padding(.top, 12)
            .padding(.trailing, 16)
        }
        .preferredColorScheme(.dark)
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                scale = min(max(lastScale * value, 1), maxScale)
            }
            .onEnded { _ in
                lastScale = scale
                if scale <= 1 {
                    withAnimation(.easeOut(duration: 0.2)) {
                        scale = 1
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1 else { return }
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }

    private func toggleZoom() {
        withAnimation(.easeOut(duration: 0.2)) {
            if scale > 1.05 {
                scale = 1
                offset = .zero
                lastOffset = .zero
            } else {
                scale = 2.5
                offset = .zero
                lastOffset = .zero
            }
            lastScale = scale
        }
    }
}
