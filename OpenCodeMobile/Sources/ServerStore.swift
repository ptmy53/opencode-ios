import Foundation
import Combine

@MainActor
final class ServerStore: ObservableObject {
    @Published private(set) var serverURL: URL?
    @Published private(set) var password: String

    private let defaults: UserDefaults
    private let urlKey = "opencode.serverURL"
    private let passwordKey = "opencode.serverPassword"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        password = defaults.string(forKey: passwordKey) ?? ""
        if let raw = defaults.string(forKey: urlKey) {
            serverURL = URL(string: raw)
        }
    }

    var client: APIClient? {
        guard let serverURL else { return nil }
        return APIClient(baseURL: serverURL, password: password)
    }

    func save(url: URL, password: String) {
        serverURL = url
        self.password = password
        defaults.set(url.absoluteString, forKey: urlKey)
        defaults.set(password, forKey: passwordKey)
    }

    func disconnect() {
        serverURL = nil
        password = ""
        defaults.removeObject(forKey: urlKey)
        defaults.removeObject(forKey: passwordKey)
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
