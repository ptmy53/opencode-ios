import SwiftUI

struct SetupView: View {
    @EnvironmentObject private var serverStore: ServerStore

    private enum Field: Hashable {
        case address
        case password
    }

    @State private var address = ""
    @State private var password = ""
    @State private var isChecking = false
    @State private var errorMessage: String?
    @State private var pendingURL: URL?
    @State private var showScanner = false
    @FocusState private var focusedField: Field?

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    hero
                    if !serverStore.servers.isEmpty {
                        savedServersSection
                    }
                    connectCard
                    if let errorMessage {
                        errorCard(errorMessage)
                    }
                    infoSection
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScannerSheet { code in
                connect(input: code)
            }
        }
    }

    // MARK: - Bölümler

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.13))
                    .frame(width: 108, height: 108)
                Circle()
                    .strokeBorder(AppTheme.accent.opacity(0.28), lineWidth: 1)
                    .frame(width: 108, height: 108)
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6)
                    )
                    .shadow(color: AppTheme.shadow, radius: 16, x: 0, y: 8)
            }
            VStack(spacing: 6) {
                Text("OpenCode")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.text)
                Text("Telefonunuzdan bilgisayarınızdaki OpenCode sunucusuna bağlanın; sohbeti başlatın, kodu uzaktan yönetin.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textWeak)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var savedServersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Kayıtlı sunucular", trailing: "\(serverStore.servers.count)")
            VStack(spacing: 8) {
                ForEach(serverStore.servers) { server in
                    Button {
                        Haptics.tap()
                        serverStore.select(server.id)
                    } label: {
                        HStack(spacing: 12) {
                            IconBadge(icon: "server.rack", tint: AppTheme.accent, size: 38)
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
                            Spacer(minLength: 4)
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.system(size: 21))
                                .foregroundStyle(AppTheme.accent)
                        }
                        .padding(11)
                        .cardSurface(cornerRadius: 16)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .contextMenu {
                        Button(role: .destructive) {
                            serverStore.remove(ids: [server.id])
                        } label: {
                            Label("Sunucuyu sil", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private var connectCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "link")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Text("Sunucuya bağlan")
                    .font(.headline)
                    .foregroundStyle(AppTheme.text)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Sunucu adresi")
                HStack(spacing: 8) {
                    Image(systemName: "network")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textTertiary)
                    TextField("192.168.1.33:4096 veya QR içeriği", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(AppTheme.text)
                        .focused($focusedField, equals: .address)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .password }
                    if !address.isEmpty {
                        Button {
                            address = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Adresi temizle")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            focusedField == .address ? AppTheme.accent.opacity(0.7) : AppTheme.border.opacity(0.55),
                            lineWidth: focusedField == .address ? 1.3 : 0.7
                        )
                )
                .disabled(isChecking)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Sunucu şifresi")
                HStack(spacing: 8) {
                    Image(systemName: "lock")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textTertiary)
                    SecureField("Boş bırakılabilir", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(AppTheme.text)
                        .focused($focusedField, equals: .password)
                        .submitLabel(.go)
                        .onSubmit { connect() }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            focusedField == .password ? AppTheme.accent.opacity(0.7) : AppTheme.border.opacity(0.55),
                            lineWidth: focusedField == .password ? 1.3 : 0.7
                        )
                )
                .disabled(isChecking)
            }

            Button(action: connect) {
                HStack(spacing: 8) {
                    if isChecking {
                        ProgressView()
                            .controlSize(.small)
                            .tint(AppTheme.onAccent)
                    } else {
                        Image(systemName: "arrow.right.circle.fill")
                    }
                    Text(isChecking ? "Kontrol ediliyor…" : "Bağlan")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isChecking)

            Button {
                Haptics.tap()
                showScanner = true
            } label: {
                Label("QR kodu ile tara", systemImage: "qrcode.viewfinder")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(isChecking)

            HStack(spacing: 5) {
                Image(systemName: "lock.shield")
                    .font(.caption2)
                Text("Şifre cihazında Anahtar Zinciri'nde saklanır.")
                    .font(.caption2)
            }
            .foregroundStyle(AppTheme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(16)
        .cardSurface(cornerRadius: 22, elevated: true)
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.warning)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let pendingURL {
                Button {
                    serverStore.upsert(
                        id: nil,
                        name: pendingURL.host ?? "Sunucu",
                        url: pendingURL,
                        password: password
                    )
                    self.pendingURL = nil
                    self.errorMessage = nil
                    Haptics.success()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Yine de kaydet")
                            .font(.footnote.weight(.semibold))
                        Text(pendingURL.absoluteString)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textWeak)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .buttonStyle(SecondaryButtonStyle(fullWidth: true, compact: true))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.warningSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(AppTheme.warning.opacity(0.35), lineWidth: 0.8)
        )
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            InfoNote(
                icon: "wifi",
                title: "Yerel bağlantı",
                message: "Bilgisayarda server/start-opencode-phone.bat dosyasını çalıştırın, telefonla aynı Wi-Fi ağında olun ve ekranda yazan adresi girin."
            )
            Rectangle()
                .fill(AppTheme.hairline)
                .frame(height: 0.5)
            InfoNote(
                icon: "globe",
                title: "Uzaktan bağlantı",
                message: "Bilgisayarda ve telefonda Tailscale/NetBird gibi bir VPN kullanın veya sunucuyu Cloudflare Tunnel gibi bir tünelle yayınlayın. Uygulamaya verilen uzak adresi (ör. https://sunucum.example.com) ve şifreyi girin."
            )
        }
        .padding(14)
        .cardSurface(cornerRadius: 20)
    }

    private var footer: some View {
        Text("OpenCode Mobile · Resmi olmayan kişisel istemci")
            .font(.caption2)
            .foregroundStyle(AppTheme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textWeak)
            .padding(.leading, 2)
    }

    // MARK: - Bağlanma

    private func connect() {
        connect(input: address)
    }

    private func connect(input: String) {
        errorMessage = nil
        pendingURL = nil
        focusedField = nil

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
                    address = ""
                    password = ""
                    Haptics.success()
                } catch {
                    errorMessage = "Eşleştirme başarısız: \(error.localizedDescription)"
                    Haptics.error()
                }
            }
            return
        }

        guard let url = ServerStore.normalize(input) else {
            errorMessage = "Geçerli bir adres girin (örnek: 192.168.1.33:4096)."
            Haptics.warning()
            return
        }
        isChecking = true
        Task {
            defer { isChecking = false }
            do {
                try await Self.probe(url, password: password)
                serverStore.upsert(id: nil, name: url.host ?? "Sunucu", url: url, password: password)
                address = ""
                password = ""
                Haptics.success()
            } catch {
                pendingURL = url
                errorMessage = error.localizedDescription
                Haptics.error()
            }
        }
    }

    private static func probe(_ url: URL, password: String) async throws {
        let client = APIClient(baseURL: url, password: password)
        _ = try await client.location()
    }
}
