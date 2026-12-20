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
                ToolbarItem(placement: .principal) {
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
                        HStack(spacing: 4) {
                            Text(serverStore.selectedServer?.name ?? "Sunucu")
                                .font(.headline)
                                .foregroundStyle(AppTheme.text)
                            Image(systemName: "chevron.down")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textWeak)
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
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
            .task { await loadSessions() }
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

    private var sessionList: some View {
        List {
            ForEach(filteredSessions) { session in
                NavigationLink(value: session) {
                    VStack(alignment: .leading, spacing: 4) {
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
                    .padding(.vertical, 3)
                }
                .listRowBackground(AppTheme.canvas)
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
        } catch {
            errorMessage = error.localizedDescription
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
