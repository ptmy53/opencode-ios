import SwiftUI

struct SettingsSheet: View {
    @EnvironmentObject private var serverStore: ServerStore
    @Environment(\.dismiss) private var dismiss

    @State private var editingID: UUID?
    @State private var name = ""
    @State private var address = ""
    @State private var password = ""
    @State private var isAdding = false
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage("textSize") private var textSize = "system"
    @AppStorage("notificationSound") private var notificationSound = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Görünüm") {
                    Picker("Tema", selection: $appearance) {
                        Text("Sistem").tag("system")
                        Text("Açık").tag("light")
                        Text("Koyu").tag("dark")
                    }
                    .pickerStyle(.segmented)

                    Picker("Yazı boyutu", selection: $textSize) {
                        Text("Sistem").tag("system")
                        Text("Küçük").tag("small")
                        Text("Büyük").tag("large")
                        Text("Çok büyük").tag("xlarge")
                    }

                    Toggle("Bildirim sesi", isOn: $notificationSound)
                        .tint(AppTheme.accent)

                    if notificationSound {
                        Button("Sesi dene") {
                            NotificationSound.shared.play()
                        }
                        .foregroundStyle(AppTheme.accent)
                    }
                }

                Section("Kayıtlı sunucular") {
                    ForEach(serverStore.servers) { server in
                        Button {
                            select(server)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(server.name)
                                        .foregroundStyle(AppTheme.text)
                                    Text(server.urlString)
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textWeak)
                                }
                                Spacer()
                                if server.id == serverStore.selectedID {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                        }
                    }
                    .onDelete(perform: delete)
                    Button("Yeni sunucu ekle") { startAdding() }
                        .foregroundStyle(AppTheme.accent)
                }

                Section(isAdding ? "Yeni sunucu" : "Sunucuyu düzenle") {
                    TextField("Ad", text: $name)
                    TextField("Adres", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Şifre", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Kaydet") { save() }
                        .disabled(ServerStore.normalize(address) == nil)
                }

                Section("Uzaktan bağlantı") {
                    Text("Aynı ağ dışından bağlanmak için bilgisayarda ve telefonda Tailscale/NetBird gibi bir VPN kullanın veya sunucuyu bir tünelle (ör. Cloudflare Tunnel) yayınlayın. Uygulamaya verilen adresi girin; erişimi sunucu şifresi korur.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textWeak)
                }

                Section("Nasıl başlatılır?") {
                    Text("Bilgisayarda server/start-opencode-phone.bat dosyasını çalıştırın. Şifre server/opencode-password.txt dosyasında.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textWeak)
                }

                Section("Uygulama") {
                    HStack {
                        Text("Sürüm")
                        Spacer()
                        Text(Self.versionText)
                            .foregroundStyle(AppTheme.textWeak)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.canvas)
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(toolbarScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear(perform: loadSelected)
        }
        .preferredColorScheme(colorScheme)
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private var toolbarScheme: ColorScheme? { colorScheme }

    static var versionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(short) (\(build))"
    }

    private func loadSelected() {
        isAdding = false
        guard let server = serverStore.selectedServer else {
            editingID = nil
            name = ""
            address = ""
            password = ""
            return
        }
        editingID = server.id
        name = server.name
        address = server.urlString
        password = server.password
    }

    private func select(_ server: SavedServer) {
        serverStore.select(server.id)
        loadSelected()
    }

    private func startAdding() {
        isAdding = true
        editingID = nil
        name = ""
        address = ""
        password = ""
    }

    private func save() {
        guard let url = ServerStore.normalize(address) else { return }
        serverStore.upsert(id: isAdding ? nil : editingID, name: name, url: url, password: password)
        isAdding = false
        loadSelected()
    }

    private func delete(at offsets: IndexSet) {
        let ids = Set(offsets.map { serverStore.servers[$0].id })
        serverStore.remove(ids: ids)
        loadSelected()
    }
}
