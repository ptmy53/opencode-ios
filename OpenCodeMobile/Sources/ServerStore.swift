import Foundation
import Combine

struct SavedServer: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var urlString: String
    var password: String

    var url: URL? { URL(string: urlString) }
}

@MainActor
final class ServerStore: ObservableObject {
    @Published private(set) var servers: [SavedServer]
    @Published private(set) var selectedID: UUID?

    private let defaults: UserDefaults
    private let serversKey = "opencode.servers"
    private let selectedKey = "opencode.selectedServer"
    private let legacyURLKey = "opencode.serverURL"
    private let legacyPasswordKey = "opencode.serverPassword"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let data = defaults.data(forKey: serversKey),
           let decoded = try? JSONDecoder().decode([SavedServer].self, from: data) {
            servers = decoded
        } else {
            servers = []
        }

        // Eski tek sunucu ayarlarını taşı.
        if servers.isEmpty,
           let legacy = defaults.string(forKey: legacyURLKey),
           let url = URL(string: legacy) {
            let migrated = SavedServer(
                id: UUID(),
                name: url.host ?? "Sunucu",
                urlString: url.absoluteString,
                password: defaults.string(forKey: legacyPasswordKey) ?? ""
            )
            servers = [migrated]
        }

        if defaults.object(forKey: selectedKey) == nil {
            selectedID = servers.first?.id
        } else if let raw = defaults.string(forKey: selectedKey),
                  let id = UUID(uuidString: raw),
                  servers.contains(where: { $0.id == id }) {
            selectedID = id
        } else {
            selectedID = nil
        }

        persist()
    }

    var selectedServer: SavedServer? {
        servers.first { $0.id == selectedID }
    }

    var serverURL: URL? { selectedServer?.url }
    var password: String { selectedServer?.password ?? "" }

    var client: APIClient? {
        guard let url = serverURL else { return nil }
        return APIClient(baseURL: url, password: password)
    }

    func select(_ id: UUID) {
        selectedID = id
        persist()
    }

    func disconnect() {
        selectedID = nil
        persist()
    }

    func upsert(id: UUID?, name: String, url: URL, password: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = cleanName.isEmpty ? (url.host ?? "Sunucu") : cleanName

        if let id, let index = servers.firstIndex(where: { $0.id == id }) {
            servers[index].name = displayName
            servers[index].urlString = url.absoluteString
            servers[index].password = password
            selectedID = id
        } else {
            let server = SavedServer(id: UUID(), name: displayName, urlString: url.absoluteString, password: password)
            servers.append(server)
            selectedID = server.id
        }
        persist()
    }

    func remove(ids: Set<UUID>) {
        servers.removeAll { ids.contains($0.id) }
        if let selectedID, ids.contains(selectedID) {
            self.selectedID = servers.first?.id
        }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(servers) {
            defaults.set(data, forKey: serversKey)
        }
        defaults.set(selectedID?.uuidString ?? "", forKey: selectedKey)
    }

    /// "192.168.1.33" veya "192.168.1.33:4096" gibi girdileri tam URL'ye çevirir.
    static func normalize(_ input: String) -> URL? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") {
            text = "http://" + text
        }
        guard var components = URLComponents(string: text),
              let host = components.host, !host.isEmpty else {
            return nil
        }
        if components.scheme == nil { components.scheme = "http" }
        if components.scheme == "http", components.port == nil { components.port = 4096 }
        // Sadece sunucu adresi: sorgu ve çapa kısmı istek yolunu bozmasın.
        components.query = nil
        components.fragment = nil
        return components.url
    }
}
