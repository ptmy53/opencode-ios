import SwiftUI

struct SessionListView: View {
    @EnvironmentObject private var serverStore: ServerStore

    @State private var sessions: [SessionSummary] = []
    @State private var path: [SessionSummary] = []
    @State private var isLoading = false
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var showSettings = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if sessions.isEmpty && isLoading {
                    ProgressView()
                } else if sessions.isEmpty {
                    emptyState
                } else {
                    sessionList
                }
            }
            .navigationTitle("OpenCode")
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
                            Image(systemName: "chevron.down")
                                .font(.caption2)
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

    private var sessionList: some View {
        List {
            ForEach(sessions) { session in
                NavigationLink(value: session) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.displayTitle)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        if let date = session.updatedDate {
                            Text(date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Henüz oturum yok")
                .font(.headline)
            Button("Yeni oturum") { createSession() }
                .buttonStyle(.borderedProminent)
        }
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
        let targets = offsets.map { sessions[$0] }
        sessions.remove(atOffsets: offsets)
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
