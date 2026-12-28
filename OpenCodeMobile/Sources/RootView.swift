import SwiftUI

struct RootView: View {
    @EnvironmentObject private var serverStore: ServerStore
    @StateObject private var viewer = ImageViewerCenter.shared

    @State private var isPairing = false
    @State private var pairingMessage: String?

    var body: some View {
        Group {
            if serverStore.serverURL != nil {
                SessionListView()
                    .id((serverStore.selectedID?.uuidString ?? "") + "|" + (serverStore.serverURL?.absoluteString ?? ""))
            } else {
                SetupView()
            }
        }
        .onOpenURL(perform: handle)
        .fullScreenCover(isPresented: $viewer.isPresented) {
            if let image = viewer.image {
                ImageViewer(image: image)
            }
        }
        .overlay {
            if isPairing {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(AppTheme.accent)
                    Text("Eşleştiriliyor…")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6)
                )
                .shadow(color: AppTheme.shadow, radius: 14, x: 0, y: 6)
            }
        }
        .alert("Eşleştirme", isPresented: pairingAlertBinding) {
            Button("Tamam") {}
        } message: {
            Text(pairingMessage ?? "")
        }
    }

    private var pairingAlertBinding: Binding<Bool> {
        Binding(
            get: { pairingMessage != nil },
            set: { if !$0 { pairingMessage = nil } }
        )
    }

    private func handle(_ url: URL) {
        guard let link = PairingLink.decode(url) else { return }
        isPairing = true
        Task {
            defer { isPairing = false }
            do {
                let result = try await link.redeem()
                serverStore.upsert(
                    id: nil,
                    name: result.url.host ?? "Sunucu",
                    url: result.url,
                    password: result.token
                )
            } catch {
                pairingMessage = "Eşleştirme başarısız: \(error.localizedDescription)"
            }
        }
    }
}
