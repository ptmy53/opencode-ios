import Foundation

struct PairingLink {
    var code: String
    var origins: [String]
    var name: String?

    static func decode(_ url: URL) -> PairingLink? {
        guard url.scheme == "opencode-ios" || url.scheme == "opencode",
              url.host == "pair",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        let items = components.queryItems ?? []
        guard let code = items.first(where: { $0.name == "code" })?.value, !code.isEmpty else {
            return nil
        }
        let origins = items.filter { $0.name == "url" }.compactMap(\.value).filter { !$0.isEmpty }
        guard !origins.isEmpty else { return nil }
        let name = items.first(where: { $0.name == "name" })?.value
        return PairingLink(code: code, origins: origins, name: name)
    }

    /// Pairing kodunu her aday adreste dener; ilk başarılı sunucuyu döndürür.
    func redeem() async throws -> (url: URL, token: String) {
        var lastError: Error = APIError.invalidURL
        for origin in origins {
            guard let base = URL(string: origin) else { continue }
            let client = APIClient(baseURL: base, password: "")
            do {
                let session = try await client.pairingSession(code: code)
                return (base, session.token)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }
}
