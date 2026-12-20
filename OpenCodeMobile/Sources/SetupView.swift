import SwiftUI

struct SetupView: View {
    @EnvironmentObject private var serverStore: ServerStore

    @State private var address = ""
    @State private var isChecking = false
    @State private var errorMessage: String?
    @State private var pendingURL: URL?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "terminal")
                        .font(.system(size: 40, weight: .semibold))
                    Text("OpenCode")
                        .font(.largeTitle.bold())
                    Text("Telefonunuzdan bilgisayarınızdaki OpenCode sunucusuna bağlanın.")
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Sunucu adresi")
                        .font(.headline)
                    TextField("192.168.1.33:4096", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .disabled(isChecking)
                    Button(action: connect) {
                        HStack {
                            if isChecking { ProgressView() }
                            Text(isChecking ? "Kontrol ediliyor…" : "Bağlan")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isChecking)
                }

                if let errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                        if let pendingURL {
                            Button("Yine de aç: \(pendingURL.absoluteString)") {
                                serverStore.save(pendingURL)
                            }
                            .font(.footnote)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Nasıl başlatılır?")
                        .font(.headline)
                    Text("1. Bilgisayarda OpenCode sunucusunu başlatın (start-opencode-phone.bat).")
                    Text("2. Telefon bilgisayarla aynı Wi-Fi ağında olsun.")
                    Text("3. Ekranda yazan adresi yukarıya girin.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private func connect() {
        guard let url = ServerStore.normalize(address) else {
            errorMessage = "Geçerli bir adres girin (örnek: 192.168.1.33:4096)."
            pendingURL = nil
            return
        }
        isChecking = true
        errorMessage = nil
        pendingURL = nil

        Task {
            defer { isChecking = false }
            do {
                try await Self.probe(url)
                serverStore.save(url)
            } catch {
                pendingURL = url
                errorMessage = "Sunucuya ulaşılamadı. Sunucu çalışıyor mu ve aynı ağda mısınız?"
            }
        }
    }

    private static func probe(_ url: URL) async throws {
        var request = URLRequest(url: url)
        request.timeoutInterval = 4
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }
}
