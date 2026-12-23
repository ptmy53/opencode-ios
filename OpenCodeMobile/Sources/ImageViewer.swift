import SwiftUI
import UIKit

/// Tam ekran görüntüleyicide gösterilecek görsel (Identifiable sarmalayıcı).
struct ZoomedImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Tam ekran görsel görüntüleyici: koyu zemin, kapat düğmesi,
/// iki parmakla yakınlaştırma ve çift dokunmayla yakınlaştırma.
struct ImageViewer: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            ZoomableImageView(image: image)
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
}

/// Görseli önce ekrana tam sığdıran, sonra iki parmakla yakınlaştırmaya izin veren
/// UIScrollView tabanlı görünüm. Yakınlaştırma bırakılınca sıfırlanmaz; sınırlar
/// (1x–8x) içinde kalır ve görsel ortalanır.
struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> FitScrollView {
        let scroll = FitScrollView()
        scroll.backgroundColor = .black
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.bouncesZoom = true
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 8
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delegate = context.coordinator

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        scroll.addSubview(imageView)
        context.coordinator.imageView = imageView

        scroll.onSizeChange = { [weak scroll] size in
            guard let scroll else { return }
            context.coordinator.fit(in: scroll, size: size)
        }

        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleDoubleTap(_:))
        )
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)
        return scroll
    }

    func updateUIView(_ scroll: FitScrollView, context: Context) {
        context.coordinator.parent = self
        if let imageView = context.coordinator.imageView, imageView.image != image {
            imageView.image = image
            context.coordinator.fit(in: scroll, size: scroll.bounds.size)
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        var parent: ZoomableImageView?
        weak var imageView: UIImageView?

        /// Görseli verilen alana oranını koruyarak sığdırır ve ortalar.
        func fit(in scroll: UIScrollView, size: CGSize) {
            guard size.width > 1, size.height > 1,
                  let imageView, let image = imageView.image,
                  image.size.width > 0, image.size.height > 0 else { return }
            scroll.zoomScale = 1
            let scale = min(size.width / image.size.width, size.height / image.size.height)
            let fitted = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            imageView.frame = CGRect(origin: .zero, size: fitted)
            scroll.contentSize = fitted
            center(imageView, in: scroll)
        }

        private func center(_ view: UIView, in scroll: UIScrollView) {
            let x = max((scroll.bounds.width - scroll.contentSize.width) * 0.5, 0)
            let y = max((scroll.bounds.height - scroll.contentSize.height) * 0.5, 0)
            view.center = CGPoint(
                x: scroll.contentSize.width * 0.5 + x,
                y: scroll.contentSize.height * 0.5 + y
            )
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            imageView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            guard let imageView else { return }
            center(imageView, in: scrollView)
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scrollView = gesture.view as? UIScrollView else { return }
            if scrollView.zoomScale > 1.05 {
                scrollView.setZoomScale(1, animated: true)
            } else {
                let target = min(3, scrollView.maximumZoomScale)
                scrollView.setZoomScale(target, animated: true)
            }
        }
    }
}

/// Boyutu değiştiğinde (ilk açılış, döndürme) haber veren kaydırma görünümü.
final class FitScrollView: UIScrollView {
    var onSizeChange: ((CGSize) -> Void)?
    private var lastSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastSize {
            lastSize = bounds.size
            onSizeChange?(bounds.size)
        }
    }
}
