import SwiftUI
import UIKit

/// Tam ekran görüntüleyicide gösterilecek görsel (Identifiable sarmalayıcı).
struct ZoomedImage: Identifiable {
    let id = UUID()
    let image: UIImage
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
