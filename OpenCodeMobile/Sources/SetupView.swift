import SwiftUI

struct SetupView: View {
    @EnvironmentObject private var serverStore: ServerStore

    @State private var address = ""
    @State private var password = ""
    @State private var isChecking = false
    @State private var errorMessage: String?
    @State private var pendingURL: URL?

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
                                    Color(UIColor.secondarySystemBackground),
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
                    TextField("192.168.1.33:4096", text: $address)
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
