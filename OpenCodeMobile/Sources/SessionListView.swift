import SwiftUI

private struct SessionGroup: Identifiable {
    let id: String
    let title: String
    let sessions: [SessionSummary]
}

struct SessionListView: View {
    @EnvironmentObject private var serverStore: ServerStore

    @State private var sessions: [SessionSummary] = []
    @State private var path: [SessionSummary] = []
    @State private var search = ""
    @State private var isLoading = true
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var showSettings = false
    @State private var activeIDs: Set<String> = []
    @State private var lastNotified: [String: Date] = [:]
    @State private var pendingPermissionCounts: [String: Int] = [:]
    @AppStorage("notificationSound") private var soundEnabled = true
    @AppStorage("appearance") private var appearance = "dark"

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AppBackground()
                content
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(toolbarScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    serverMenu
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        toolbarIcon("gearshape.fill")
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Ayarlar")

                    Button {
                        createSession()
                    } label: {
                        if isCreating {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(AppTheme.text)
                                .frame(width: 34, height: 34)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.6))
                        } else {
                            toolbarIcon("square.and.pencil")
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                    .disabled(isCreating)
                    .accessibilityLabel("Yeni sohbet")
                }
            }
            .navigationDestination(for: SessionSummary.self) { session in
                ChatView(session: session)
            }
            .refreshable { await loadSessions() }
            .task {
                await loadSessions()
                await pollUpdates()
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
                    .environmentObject(serverStore)
            }
            .alert("Hata", isPresented: errorBinding) {
                Button("Tamam") {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: - Üst çubuk

    private func toolbarIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(AppTheme.text)
            .frame(width: 34, height: 34)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.6))
    }

    private var serverMenu: some View {
        Menu {
            Section("Sunucular") {
                ForEach(serverStore.servers) { server in
                    Button {
                        serverStore.select(server.id)
                    } label: {
                        if server.id == serverStore.selectedID {
                            Label(server.name, systemImage: "checkmark")
                        } else {
                            Text(server.name)
                        }
                    }
                }
            }
            Divider()
            Button {
                showSettings = true
            } label: {
                Label("Sunucuları yönet…", systemImage: "gearshape")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "server.rack")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Text(serverShortName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: 178, alignment: .leading)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.6))
        }
        .accessibilityLabel("Sunucu seç")
    }

    private var serverShortName: String {
        guard let server = serverStore.selectedServer else { return "Sunucu" }
        let raw: String
        if let host = server.url?.host, !host.isEmpty {
            raw = host
        } else {
            raw = server.name
        }
        guard raw.count > 20 else { return raw }
        return String(raw.prefix(9)) + "…" + String(raw.suffix(8))
    }

    // MARK: - İçerik

    @ViewBuilder
    private var content: some View {
        if sessions.isEmpty && isLoading {
            loadingView
        } else if sessions.isEmpty && search.isEmpty {
            emptyState
        } else if filteredSessions.isEmpty {
            noResultsState
        } else {
            sessionList
                .overlay(alignment: .bottomTrailing) {
                    newChatFAB
                        .padding(.trailing, 16)
                        .padding(.bottom, 14)
                }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(AppTheme.accent)
            Text("Oturumlar yükleniyor…")
                .font(.footnote)
                .foregroundStyle(AppTheme.textWeak)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 46, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6)
                    )
                    .shadow(color: AppTheme.shadow, radius: 8, x: 0, y: 4)
                VStack(alignment: .leading, spacing: 1) {
                    Text(greeting)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.accent)
                    Text("OpenCode")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.text)
                }
                Spacer(minLength: 0)
            }
            Text("Projene bağlan, sohbet başlat ve çalışmayı takip et.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textWeak)
            HStack(spacing: 7) {
                statChip(
                    icon: "bubble.left.and.bubble.right.fill",
                    tint: AppTheme.accent,
                    text: "\(sessions.count) oturum"
                )
                if !activeIDs.isEmpty {
                    statChip(
                        icon: "bolt.fill",
                        tint: AppTheme.success,
                        text: "\(activeIDs.count) çalışıyor",
                        pulsing: true
                    )
                }
                if pendingTotal > 0 {
                    statChip(
                        icon: "hand.raised.fill",
                        tint: AppTheme.warning,
                        text: "\(pendingTotal) onay"
                    )
                }
            }
        }
        .padding(.top, 6)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 6..<12: return "Günaydın"
        case 12..<18: return "İyi günler"
        default: return "İyi akşamlar"
        }
    }

    private var pendingTotal: Int {
        pendingPermissionCounts.values.reduce(0, +)
    }

    private func statChip(icon: String, tint: Color, text: String, pulsing: Bool = false) -> some View {
        HStack(spacing: 5) {
            if pulsing {
                PulsingDot(color: tint, size: 5)
                    .frame(width: 8, height: 8)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.22), lineWidth: 0.6))
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(search.isEmpty ? AppTheme.textTertiary : AppTheme.accent)
            TextField("Oturum ara", text: $search)
                .textFieldStyle(.plain)
                .foregroundStyle(AppTheme.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aramayı temizle")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    search.isEmpty ? AppTheme.border.opacity(0.55) : AppTheme.accent.opacity(0.65),
                    lineWidth: search.isEmpty ? 0.7 : 1.2
                )
        )
        .shadow(color: AppTheme.softShadow, radius: 6, x: 0, y: 2)
    }

    private var sessionList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                searchField
                    .padding(.top, 14)
                ForEach(groupedSessions) { group in
                    SectionHeader(title: group.title, trailing: "\(group.sessions.count)")
                        .padding(.top, 18)
                        .padding(.bottom, 8)
                        .padding(.horizontal, 2)
                    VStack(spacing: 8) {
                        ForEach(group.sessions) { session in
                            NavigationLink(value: session) {
                                sessionCard(session)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .contextMenu {
                                Button(role: .destructive) {
                                    deleteSession(session)
                                } label: {
                                    Label("Sil", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                Color.clear
                    .frame(height: 80)
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var newChatFAB: some View {
        Button {
            createSession()
        } label: {
            HStack(spacing: 7) {
                if isCreating {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(AppTheme.onAccent)
                } else {
                    Image(systemName: "plus.bubble.fill")
                        .font(.system(size: 15, weight: .semibold))
                }
                Text("Yeni sohbet")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(AppTheme.onAccent)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background(AppTheme.accentFill, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6))
            .shadow(color: AppTheme.accent.opacity(0.35), radius: 14, x: 0, y: 7)
            .shadow(color: AppTheme.shadow, radius: 8, x: 0, y: 3)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(isCreating)
        .accessibilityLabel("Yeni sohbet başlat")
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.12))
                    .frame(width: 92, height: 92)
                Circle()
                    .strokeBorder(AppTheme.accent.opacity(0.28), lineWidth: 1)
                    .frame(width: 92, height: 92)
                OpenCodeMark(size: 38)
            }
            Text("Henüz oturum yok")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.text)
            Text("İlk sohbetini başlatmak için aşağıdaki butona dokun. OpenCode bilgisayarındaki projede çalışacak.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textWeak)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                createSession()
            } label: {
                HStack(spacing: 7) {
                    if isCreating {
                        ProgressView().controlSize(.mini).tint(AppTheme.onAccent)
                    } else {
                        Image(systemName: "plus.bubble.fill")
                    }
                    Text("Yeni sohbet başlat")
                }
            }
            .buttonStyle(PrimaryButtonStyle(fullWidth: false))
            .disabled(isCreating)
            .padding(.top, 4)
            Button {
                Task { await loadSessions() }
            } label: {
                Label("Yenile", systemImage: "arrow.clockwise")
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: false, compact: true))
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var noResultsState: some View {
        VStack(spacing: 12) {
            IconBadge(icon: "magnifyingglass", tint: AppTheme.textWeak, size: 56)
            Text("Sonuç bulunamadı")
                .font(.headline)
                .foregroundStyle(AppTheme.text)
            Text("“\(search)” için bir oturum yok. Farklı bir kelime dene.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textWeak)
                .multilineTextAlignment(.center)
            Button("Aramayı temizle") {
                search = ""
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: false, compact: true))
            .padding(.top, 4)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sessionCard(_ session: SessionSummary) -> some View {
        let running = activeIDs.contains(session.id)
        let waiting = (pendingPermissionCounts[session.id] ?? 0) > 0
        let tint = accent(for: session)
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.28), tint.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(tint.opacity(0.30), lineWidth: 0.7)
                    .frame(width: 44, height: 44)
                Text(initial(for: session))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(session.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.text)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    if let date = session.updatedDate {
                        Image(systemName: "clock")
                            .font(.system(size: 9, weight: .semibold))
                        Text(timestamp(date))
                            .lineLimit(1)
                    }
                    if let model = session.model {
                        Text("·")
                        Text(model.id)
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(AppTheme.textWeak)
            }
            Spacer(minLength: 4)
            trailingStatus(running: running, waiting: waiting)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    waiting
                        ? AppTheme.warning.opacity(0.55)
                        : (running ? AppTheme.accent.opacity(0.5) : AppTheme.border.opacity(0.5)),
                    lineWidth: waiting || running ? 1 : 0.6
                )
        )
        .shadow(color: AppTheme.softShadow, radius: 8, x: 0, y: 3)
    }

    @ViewBuilder
    private func trailingStatus(running: Bool, waiting: Bool) -> some View {
        if waiting {
            HStack(spacing: 4) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 9, weight: .bold))
                Text("Onay")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(AppTheme.warning)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(AppTheme.warningSoft, in: Capsule())
        } else if running {
            HStack(spacing: 4) {
                PulsingDot(color: AppTheme.accent, size: 5)
                    .frame(width: 8, height: 8)
                Text("Çalışıyor")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(AppTheme.accentSoft, in: Capsule())
        } else {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppTheme.textTertiary)
                .padding(.trailing, 2)
        }
    }

    private func timestamp(_ date: Date) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "Bugün, \(time)" }
        if calendar.isDateInYesterday(date) { return "Dün, \(time)" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private var filteredSessions: [SessionSummary] {
        guard !search.isEmpty else { return sessions }
        return sessions.filter { $0.displayTitle.localizedCaseInsensitiveContains(search) }
    }

    private var groupedSessions: [SessionGroup] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        var today: [SessionSummary] = []
        var yesterday: [SessionSummary] = []
        var week: [SessionSummary] = []
        var older: [SessionSummary] = []

        for session in filteredSessions {
            guard let date = session.updatedDate else {
                older.append(session)
                continue
            }
            if calendar.isDateInToday(date) {
                today.append(session)
            } else if calendar.isDateInYesterday(date) {
                yesterday.append(session)
            } else if let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: todayStart).day,
                      days >= 0, days < 7 {
                week.append(session)
            } else {
                older.append(session)
            }
        }

        var groups: [SessionGroup] = []
        if !today.isEmpty {
            groups.append(SessionGroup(id: "today", title: "Bugün", sessions: today))
        }
        if !yesterday.isEmpty {
            groups.append(SessionGroup(id: "yesterday", title: "Dün", sessions: yesterday))
        }
        if !week.isEmpty {
            groups.append(SessionGroup(id: "week", title: "Bu hafta", sessions: week))
        }
        if !older.isEmpty {
            groups.append(SessionGroup(id: "older", title: "Daha eski", sessions: older))
        }
        return groups
    }

    private var toolbarScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private static let accents: [Color] = [
        AppTheme.dynamic(light: 0x2E7DE9, dark: 0x7AA2F7),
        AppTheme.dynamic(light: 0x6A7EF3, dark: 0xB4BEFE),
        AppTheme.dynamic(light: 0x7C6BF5, dark: 0xBD93F9),
        AppTheme.dynamic(light: 0x31748F, dark: 0x9CCFD8),
        AppTheme.dynamic(light: 0x0969DA, dark: 0x58A6FF),
        AppTheme.dynamic(light: 0x1F7A4D, dark: 0x96E3A6),
        AppTheme.dynamic(light: 0xA8326B, dark: 0xF799C6),
        AppTheme.dynamic(light: 0xB05A1F, dark: 0xFAB283),
    ]

    private func accent(for session: SessionSummary) -> Color {
        let sum = session.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return Self.accents[abs(sum) % Self.accents.count]
    }

    private func initial(for session: SessionSummary) -> String {
        String(session.displayTitle.prefix(1)).uppercased()
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    // MARK: - Veri

    @MainActor
    private func loadSessions() async {
        guard let client = serverStore.client else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched = try await client.sessions()
            sessions = fetched.filter { !$0.isArchived }
            BackgroundState.storeSessionStamps(sessions)
            if let active = try? await client.activeSessions() {
                activeIDs = active
            }
            await refreshPendingPermissions(client)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func refreshPendingPermissions(_ client: APIClient) async {
        guard let requests = try? await client.pendingPermissions() else { return }
        var counts: [String: Int] = [:]
        for request in requests {
            counts[request.sessionID, default: 0] += 1
        }
        if counts != pendingPermissionCounts {
            pendingPermissionCounts = counts
        }
    }

    /// Oturum listesi açıkken başka sohbetlerdeki yeni asistan mesajlarını bildirir ve
    /// çalışan sohbetlerin karşısında çark gösterir.
    @MainActor
    private func pollUpdates() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled, let client = serverStore.client else { continue }
            BackgroundState.storeServer(serverStore.selectedServer)

            if let active = try? await client.activeSessions() {
                if active != activeIDs {
                    activeIDs = active
                }
            }
            await refreshPendingPermissions(client)

            guard let fetched = try? await client.sessions() else { continue }
            let fresh = fetched.filter { !$0.isArchived }
            let openID = UserDefaults.standard.string(forKey: "activeSessionID") ?? ""

            // Yalnızca içeriği değişen ya da yeni oturumları incele; hepsini her turda
            // mesaj uç noktasıyla sorgulamak ağır olur.
            let known = sessions
            for session in fresh where session.id != openID {
                let oldSession = known.first { $0.id == session.id }
                let isNewSession = oldSession == nil
                guard isNewSession || oldSession?.time.updated != session.time.updated else { continue }
                // Yeni oturumda başlangıç parmak izi kaydedilir, bildirim üretilmez.
                let hasMessage = await BackgroundState.hasNewAssistantMessage(client, sessionID: session.id)
                guard hasMessage else { continue }
                let now = Date()
                if now.timeIntervalSince(lastNotified[session.id] ?? .distantPast) > 12 {
                    lastNotified[session.id] = now
                    AppNotifications.show(title: session.displayTitle, body: "Yeni mesaj", sound: false)
                    if soundEnabled {
                        NotificationSound.shared.play()
                    }
                }
            }
            sessions = fresh
            BackgroundState.storeSessionStamps(fresh)
        }
    }

    private func deleteSession(_ session: SessionSummary) {
        guard let client = serverStore.client else { return }
        sessions.removeAll { $0.id == session.id }
        Task {
            try? await client.deleteSession(session.id)
        }
    }

    private func createSession() {
        guard let client = serverStore.client else { return }
        isCreating = true
        Haptics.tap()
        Task {
            defer { isCreating = false }
            do {
                let location = try await client.location()
                let session = try await client.createSession(directory: location.directory)
                sessions.insert(session, at: 0)
                path.append(session)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
