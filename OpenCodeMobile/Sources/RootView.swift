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
                ProgressView("Eşleştiriliyor…")
                    .padding(20)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
