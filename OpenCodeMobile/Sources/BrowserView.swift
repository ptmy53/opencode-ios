import SwiftUI

struct BrowserView: View {
    let serverURL: URL
    @EnvironmentObject private var serverStore: ServerStore

    @State private var reloadToken = 0
    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var errorText = ""
    @State private var showSettings = false

    var body: some View {
        ZStack {
            WebView(
                url: serverURL,
                reloadToken: reloadToken,
                isLoading: $isLoading,
                loadFailed: $loadFailed,
                errorText: $errorText
            )
            .ignoresSafeArea(edges: .bottom)

            if isLoading {
                VStack {
                    ProgressView()
                        .padding(8)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.top, 8)
                    Spacer()
                }
            }

            if loadFailed {
                errorCard
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    controlButton(icon: "arrow.clockwise") {
                        loadFailed = false
                        reloadToken += 1
                    }
                    controlButton(icon: "gearshape") {
                        showSettings = true
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environmentObject(serverStore)
        }
    }

    private var errorCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 32))
                .foregroundStyle(.orange)
            Text("Sunucuya ulaşılamadı")
                .font(.headline)
            Text(serverURL.absoluteString)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            if !errorText.isEmpty {
                Text(errorText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                Button("Tekrar Dene") {
                    loadFailed = false
                    reloadToken += 1
                }
                .buttonStyle(.borderedProminent)
                Button("Ayarlar") {
                    showSettings = true
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(20)
        .frame(maxWidth: 320)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .padding()
    }

    private func controlButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
    }
}
