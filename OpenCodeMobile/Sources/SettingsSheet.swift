import SwiftUI

struct SettingsSheet: View {
    @EnvironmentObject private var serverStore: ServerStore
    @Environment(\.dismiss) private var dismiss

    @State private var address = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Sunucu") {
                    TextField("192.168.1.33:4096", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Sunucu şifresi", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Kaydet") {
                        guard let url = ServerStore.normalize(address) else { return }
                        serverStore.save(url: url, password: password)
                        dismiss()
                    }
                    Button("Bağlantıyı kes", role: .destructive) {
                        serverStore.disconnect()
                        dismiss()
                    }
                }

                Section("Nasıl başlatılır?") {
                    Text("Bilgisayarda server/start-opencode-phone.bat dosyasını çalıştırın. Telefon aynı Wi-Fi ağında olmalı. Şifre konsolda yazar (server/opencode-password.txt).")
                        .font(.footnote)
                }
            }
            .navigationTitle("Ayarlar")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
            .onAppear {
                address = serverStore.serverURL?.absoluteString ?? ""
                password = serverStore.password
            }
        }
    }
}
