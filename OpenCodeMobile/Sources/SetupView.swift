import SwiftUI

struct SetupView: View {
    @EnvironmentObject private var serverStore: ServerStore

    @State private var address = ""
    @State private var password = ""
    @State private var isChecking = false
    @State private var errorMessage: String?
    @State private var pendingURL: URL?
    @State private var showScanner = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    Text("OpenCode")
                        .font(.largeTitle.bold())
                        .foregroundStyle(AppTheme.text)
                    Text("Telefonunuzdan bilgisayarınızdaki OpenCode sunucusuna bağlanın.")
                        .foregroundStyle(.secondary)
                }

                if !serverStore.servers.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Kayıtlı sunucular")
                            .font(.headline)
                        ForEach(serverStore.servers) { server in
                            Button {
                                serverStore.select(server.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(server.name)
                                            .foregroundStyle(.primary)
                                        Text(server.urlString)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .background(
                                    AppTheme.canvasWeak,
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Yeni sunucu")
                        .font(.headline)
                    TextField("192.168.1.33:4096 veya QR içeriği", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .disabled(isChecking)

                    SecureField("Sunucu şifresi (boş bırakılabilir)", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .disabled(isChecking)

                    HStack(spacing: 12) {
                        Button(action: connect) {
                            HStack {
                                if isChecking { ProgressView() }
                                Text(isChecking ? "Kontrol ediliyor…" : "Bağlan")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isChecking)

                        Button {
                            showScanner = true
                        } label: {
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 20))
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.bordered)
                        .disabled(isChecking)
                    }
                }

                if let errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                        if let pendingURL {
                            Button("Yine de kaydet: \(pendingURL.absoluteString)") {
                                serverStore.upsert(
                                    id: nil,
                                    name: pendingURL.host ?? "Sunucu",
                                    url: pendingURL,
                                    password: password
                                )
                            }
                            .font(.footnote)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Yerel bağlantı")
                        .font(.headline)
                    Text("Bilgisayarda server/start-opencode-phone.bat dosyasını çalıştırın, telefonla aynı Wi-Fi ağında olun ve ekranda yazan adresi girin.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Uzaktan bağlantı")
                        .font(.headline)
                    Text("Bilgisayarda ve telefonda Tailscale/NetBird gibi bir VPN kullanın veya sunucuyu Cloudflare Tunnel gibi bir tünelle yayınlayın. Uygulamaya verilen uzak adresi (ör. https://sunucum.example.com) ve şifreyi girin.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .background(AppTheme.canvas.ignoresSafeArea())
        .fullScreenCover(isPresented: $showScanner) {
            ScannerSheet { code in
                connect(input: code)
            }
        }
    }

    private func connect() {
        connect(input: address)
    }

    private func connect(input: String) {
        errorMessage = nil
        pendingURL = nil

        // QR / eşleştirme yükü ise kodu sunucuda jetonla değiştir.
        if let link = PairingLink.decodeText(input) {
            isChecking = true
            Task {
                defer { isChecking = false }
                do {
                    let result = try await link.redeem()
                    serverStore.upsert(
                        id: nil,
                        name: link.name ?? result.url.host ?? "Sunucu",
                        url: result.url,
                        password: result.token
                    )
                } catch {
                    errorMessage = "Eşleştirme başarısız: \(error.localizedDescription)"
                }
            }
            return
        }

        guard let url = ServerStore.normalize(input) else {
            errorMessage = "Geçerli bir adres girin (örnek: 192.168.1.33:4096)."
            return
        }
        isChecking = true
        Task {
            defer { isChecking = false }
            do {
                try await Self.probe(url, password: password)
                serverStore.upsert(id: nil, name: url.host ?? "Sunucu", url: url, password: password)
            } catch {
                pendingURL = url
                errorMessage = error.localizedDescription
            }
        }
    }

    private static func probe(_ url: URL, password: String) async throws {
        let client = APIClient(baseURL: url, password: password)
        _ = try await client.location()
    }
}
