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

                VStack(alignment: .leading, spacing: 12) {
                    Text("Sunucu adresi")
                        .font(.headline)
                    TextField("192.168.1.33:4096", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .disabled(isChecking)

                    Text("Sunucu şifresi")
                        .font(.headline)
                    SecureField("Konsolda yazan şifre (boş bırakılabilir)", text: $password)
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
                                serverStore.save(url: pendingURL, password: password)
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
                    Text("3. Ekranda yazan adresi ve şifreyi yukarıya girin.")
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
                serverStore.save(url: url, password: password)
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
