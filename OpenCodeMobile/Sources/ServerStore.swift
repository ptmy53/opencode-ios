import Foundation
import Combine

@MainActor
final class ServerStore: ObservableObject {
    @Published private(set) var serverURL: URL?

    private let defaults: UserDefaults
    private let storageKey = "opencode.serverURL"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.string(forKey: storageKey) {
            serverURL = URL(string: raw)
        }
    }

    func save(_ url: URL) {
        serverURL = url
        defaults.set(url.absoluteString, forKey: storageKey)
    }

    func disconnect() {
        serverURL = nil
        defaults.removeObject(forKey: storageKey)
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
        return components.url
    }
}
