import Foundation

struct PairingLink {
    struct Payload: Decodable {
        var code: String
        var urls: [String]
        var name: String?
    }

    var code: String
    var origins: [String]
    var name: String?

    /// QR içeriğini anlar: deep link, https://opencode.ai/pair#... sayfası ya da ham JSON yükü.
    static func decodeText(_ text: String) -> PairingLink? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("{") {
            return decodeRawPayload(trimmed)
        }
        guard let url = URL(string: trimmed) else { return nil }
        if let link = decode(url) { return link }
        if url.host?.lowercased() == "opencode.ai", url.path == "/pair" || url.path == "/pair/" {
            guard let fragment = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedFragment,
                  let data = base64URLDecode(fragment) else { return nil }
            return decodePayloadData(data)
        }
        return nil
    }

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

    private static func decodeRawPayload(_ text: String) -> PairingLink? {
        guard let data = text.data(using: .utf8) else { return nil }
        return decodePayloadData(data)
    }

    private static func decodePayloadData(_ data: Data) -> PairingLink? {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              !payload.code.isEmpty,
              !payload.urls.isEmpty else {
            return nil
        }
        return PairingLink(code: payload.code, origins: payload.urls, name: payload.name)
    }

    private static func base64URLDecode(_ text: String) -> Data? {
        var base64 = text
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 {
            base64 += "="
        }
        return Data(base64Encoded: base64)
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
