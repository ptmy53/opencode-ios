import SwiftUI
import UIKit

struct SettingsSheet: View {
    @EnvironmentObject private var serverStore: ServerStore
    @Environment(\.dismiss) private var dismiss

    @State private var editingID: UUID?
    @State private var name = ""
    @State private var address = ""
    @State private var password = ""
    @State private var isAdding = false
    @State private var isTesting = false
    @State private var testMessage: String?
    @State private var testOK = false
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage("textSize") private var textSize = "system"
    @AppStorage("notificationSound") private var notificationSound = true

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        appearanceSection
                        serversSection
                        editSection
                        appSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 36)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(toolbarScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear(perform: loadSelected)
        }
        .preferredColorScheme(colorScheme)
    }

    // MARK: - Görünüm

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Görünüm")
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tema")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                    Picker("Tema", selection: $appearance) {
                        Text("Sistem").tag("system")
                        Text("Açık").tag("light")
                        Text("Koyu").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 12)

                divider

                HStack {
                    Text("Yazı boyutu")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                    Spacer(minLength: 8)
                    Picker("Yazı boyutu", selection: $textSize) {
                        Text("Sistem").tag("system")
                        Text("Küçük").tag("small")
                        Text("Büyük").tag("large")
                        Text("Çok büyük").tag("xlarge")
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(AppTheme.accent)
                }
                .padding(.vertical, 10)

                divider

                Toggle(isOn: $notificationSound) {
                    Text("Bildirim sesi")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                }
                .tint(AppTheme.accent)
                .padding(.vertical, 6)

                if notificationSound {
                    divider
                    Button {
                        Haptics.tap()
                        NotificationSound.shared.play()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(AppTheme.accent)
                            Text("Sesi dene")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.text)
                            Spacer(minLength: 0)
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(AppTheme.accent)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .cardSurface(cornerRadius: 18)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(AppTheme.hairline)
            .frame(height: 0.6)
    }

    // MARK: - Sunucular

    private var serversSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Kayıtlı sunucular", trailing: "\(serverStore.servers.count)")
            VStack(spacing: 0) {
                if serverStore.servers.isEmpty {
                    Text("Henüz kayıtlı sunucu yok.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textWeak)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                } else {
                    ForEach(serverStore.servers) { server in
                        serverRow(server)
                        divider
                    }
                }
                Button {
                    startAdding()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(AppTheme.accent)
                        Text("Yeni sunucu ekle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .cardSurface(cornerRadius: 18)
        }
    }

    private func serverRow(_ server: SavedServer) -> some View {
        let isSelected = server.id == serverStore.selectedID
        let isEditing = !isAddingMode && server.id == editingID
        return Button {
            select(server)
        } label: {
            HStack(spacing: 10) {
                IconBadge(icon: "server.rack", tint: isSelected ? AppTheme.accent : AppTheme.textWeak, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(server.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.text)
                        .lineLimit(1)
                    Text(server.urlString)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textWeak)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 6)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.accent)
                }
                if isEditing {
                    Image(systemName: "pencil.circle.fill")
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                select(server)
            } label: {
                Label("Düzenle", systemImage: "pencil")
            }
            Button(role: .destructive) {
                delete(server)
            } label: {
                Label("Sil", systemImage: "trash")
            }
        }
    }

    // MARK: - Sunucu düzenleme

    private var isAddingMode: Bool {
        isAdding || serverStore.servers.isEmpty
    }

    private var editSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: isAddingMode ? "Yeni sunucu" : "Sunucuyu düzenle")
            VStack(alignment: .leading, spacing: 12) {
                fieldBlock(title: "Ad") {
                    fieldInput("Sunucu adı (ör. Ev bilgisayarı)", text: $name)
                }
                fieldBlock(title: "Adres") {
                    fieldInput("192.168.1.33:4096 veya https://…", text: $address, keyboard: .URL)
                }
                fieldBlock(title: "Şifre") {
                    fieldInput("Sunucu şifresi", text: $password, secure: true)
                }

                Button {
                    save()
                } label: {
                    Label(isAddingMode ? "Sunucuyu ekle" : "Kaydet", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(ServerStore.normalize(address) == nil)

                Button {
                    testConnection()
                } label: {
                    HStack(spacing: 7) {
                        if isTesting {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(AppTheme.text)
                        } else {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                                .foregroundStyle(AppTheme.accent)
                        }
                        Text(isTesting ? "Test ediliyor…" : "Bağlantıyı test et")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(isTesting || ServerStore.normalize(address) == nil)

                if let testMessage {
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: testOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(testOK ? AppTheme.success : AppTheme.danger)
                        Text(testMessage)
                            .font(.caption)
                            .foregroundStyle(testOK ? AppTheme.success : AppTheme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        testOK ? AppTheme.successSoft : AppTheme.dangerSoft,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }

                if isAddingMode && !serverStore.servers.isEmpty {
                    Button("İptal") {
                        loadSelected()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }

                if !isAddingMode, let editingID {
                    Button(role: .destructive) {
                        deleteSelected(editingID)
                    } label: {
                        Label("Sunucuyu sil", systemImage: "trash")
                    }
                    .buttonStyle(DestructiveButtonStyle())
                }
            }
            .padding(14)
            .cardSurface(cornerRadius: 18)
            .onChange(of: address) { _ in
                testMessage = nil
            }
            .onChange(of: password) { _ in
                testMessage = nil
            }
        }
    }

    private func fieldBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textWeak)
                .padding(.leading, 2)
            content()
        }
    }

    @ViewBuilder
    private func fieldInput(_ placeholder: String, text: Binding<String>, secure: Bool = false, keyboard: UIKeyboardType = .default) -> some View {
        Group {
            if secure {
                SecureField(placeholder, text: text)
            } else {
                TextField(placeholder, text: text)
                    .keyboardType(keyboard)
            }
        }
        .textInputAutocapitalization(keyboard == .URL ? .never : .sentences)
        .autocorrectionDisabled(keyboard == .URL)
        .foregroundStyle(AppTheme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.7)
        )
    }

    // MARK: - Uygulama bilgisi

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Bağlantı ve uygulama")
            VStack(alignment: .leading, spacing: 12) {
                InfoNote(
                    icon: "globe",
                    title: "Uzaktan bağlantı",
                    message: "Aynı ağ dışından bağlanmak için bilgisayarda ve telefonda Tailscale/NetBird gibi bir VPN kullanın veya sunucuyu bir tünelle (ör. Cloudflare Tunnel) yayınlayın. Erişimi sunucu şifresi korur."
                )
                divider
                InfoNote(
                    icon: "play.circle",
                    title: "Nasıl başlatılır?",
                    message: "Bilgisayarda server/start-opencode-phone.bat dosyasını çalıştırın. Şifre server/opencode-password.txt dosyasında."
                )
                divider
                HStack(spacing: 10) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(AppTheme.textWeak)
                    Text("Sürüm")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                    Spacer(minLength: 0)
                    Text(Self.versionText)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textWeak)
                }
            }
            .padding(14)
            .cardSurface(cornerRadius: 18)
            Text("OpenCode Mobile · Resmi olmayan kişisel istemci")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 2)
        }
    }

    // MARK: - Durum ve eylemler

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
        testMessage = nil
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
        Haptics.tap()
        serverStore.select(server.id)
        loadSelected()
        editingID = server.id
        name = server.name
        address = server.urlString
        password = server.password
    }

    private func startAdding() {
        Haptics.tap()
        isAdding = true
        editingID = nil
        name = ""
        address = ""
        password = ""
        testMessage = nil
    }

    private func save() {
        guard let url = ServerStore.normalize(address) else { return }
        let targetID: UUID? = isAddingMode ? nil : editingID
        serverStore.upsert(id: targetID, name: name, url: url, password: password)
        isAdding = false
        loadSelected()
        Haptics.success()
    }

    private func testConnection() {
        guard let url = ServerStore.normalize(address) else { return }
        isTesting = true
        testMessage = nil
        let secret = password
        Task { @MainActor in
            defer { isTesting = false }
            do {
                let client = APIClient(baseURL: url, password: secret)
                let location = try await client.location()
                testOK = true
                testMessage = "Bağlantı başarılı · \(location.directory)"
                Haptics.success()
            } catch {
                testOK = false
                testMessage = error.localizedDescription
                Haptics.error()
            }
        }
    }

    private func delete(_ server: SavedServer) {
        Haptics.warning()
        serverStore.remove(ids: [server.id])
        loadSelected()
    }

    private func deleteSelected(_ id: UUID) {
        Haptics.warning()
        serverStore.remove(ids: [id])
        loadSelected()
    }
}
