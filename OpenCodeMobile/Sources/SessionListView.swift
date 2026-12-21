import SwiftUI

struct SessionListView: View {
    @EnvironmentObject private var serverStore: ServerStore

    @State private var sessions: [SessionSummary] = []
    @State private var path: [SessionSummary] = []
    @State private var search = ""
    @State private var isLoading = false
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var showSettings = false
    @State private var activeIDs: Set<String> = []
    @State private var lastNotified: [String: Date] = [:]
    @AppStorage("notificationSound") private var soundEnabled = true

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if sessions.isEmpty && isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredSessions.isEmpty {
                    emptyState
                } else {
                    sessionList
                }
            }
            .background(AppTheme.canvas)
            .navigationTitle("OpenCode")
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Oturum ara")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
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
                        Divider()
                        Button("Sunucuları yönet…") { showSettings = true }
                    } label: {
                        Image(systemName: "server.rack")
                    }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    Button {
                        createSession()
                    } label: {
                        if isCreating { ProgressView() } else { Image(systemName: "square.and.pencil") }
                    }
                    .disabled(isCreating)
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

    private var filteredSessions: [SessionSummary] {
        guard !search.isEmpty else { return sessions }
        return sessions.filter { $0.displayTitle.localizedCaseInsensitiveContains(search) }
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

    private var sessionList: some View {
        List {
            ForEach(filteredSessions) { session in
                NavigationLink(value: session) {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(accent(for: session).opacity(0.18))
                            .frame(width: 38, height: 38)
                            .overlay(
                                Text(initial(for: session))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(accent(for: session))
                            )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.displayTitle)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppTheme.text)
                                .lineLimit(1)
                            if let date = session.updatedDate {
                                Text(date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textWeak)
                            }
                        }
                        if activeIDs.contains(session.id) {
                            Spacer()
                            ProgressView()
                                .controlSize(.mini)
                        }
                    }
                    .padding(.vertical, 3)
                }
                .listRowBackground(accent(for: session).opacity(0.05))
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(AppTheme.canvas)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            OpenCodeMark(size: 34)
            Text(search.isEmpty ? "Henüz oturum yok" : "Sonuç yok")
                .font(.headline)
                .foregroundStyle(AppTheme.text)
            if search.isEmpty {
                Button("Yeni oturum") { createSession() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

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
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Oturum listesi açıkken başka sohbetlerdeki yeni mesajları bildirir ve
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

            guard let fetched = try? await client.sessions() else { continue }
            let fresh = fetched.filter { !$0.isArchived }
            let openID = UserDefaults.standard.string(forKey: "activeSessionID") ?? ""
            var previous: [String: Double] = [:]
            for session in sessions {
                if let updated = session.time.updated {
                    previous[session.id] = updated
                }
            }
            for session in fresh where session.id != openID {
                guard let updated = session.time.updated,
                      let old = previous[session.id],
                      updated > old + 1 else { continue }
                guard await BackgroundState.hasNewAssistantMessage(client, sessionID: session.id) else { continue }
                let now = Date()
                if now.timeIntervalSince(lastNotified[session.id] ?? .distantPast) > 20 {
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

    private func createSession() {
        guard let client = serverStore.client else { return }
        isCreating = true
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

    private func delete(at offsets: IndexSet) {
        guard let client = serverStore.client else { return }
        let targets = offsets.map { filteredSessions[$0] }
        let targetIDs = Set(targets.map(\.id))
        sessions.removeAll { targetIDs.contains($0.id) }
        Task {
            for session in targets {
                do {
                    try await client.deleteSession(session.id)
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
