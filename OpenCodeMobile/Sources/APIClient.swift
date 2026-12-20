import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case http(Int)
    case decoding

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Geçersiz sunucu adresi."
        case .invalidResponse:
            return "Sunucudan geçersiz yanıt geldi."
        case .http(let code):
            if code == 401 {
                return "Sunucu şifresi hatalı veya eksik (HTTP 401)."
            }
            return "Sunucu HTTP \(code) döndürdü."
        case .decoding:
            return "Sunucu yanıtı okunamadı."
        }
    }
}

struct APIClient {
    let baseURL: URL
    let password: String

    func location() async throws -> ServerLocation {
        try await request("/api/location")
    }

    func sessions() async throws -> [SessionSummary] {
        let box: DataBox<[SessionSummary]> = try await request(
            "/api/session",
            query: [
                URLQueryItem(name: "limit", value: "100"),
                URLQueryItem(name: "parentID", value: "null"),
                URLQueryItem(name: "archived", value: "false"),
                URLQueryItem(name: "order", value: "desc"),
            ]
        )
        return box.data
    }

    func createSession(directory: String) async throws -> SessionSummary {
        let body = try JSONSerialization.data(withJSONObject: ["location": ["directory": directory]])
        let box: DataBox<SessionSummary> = try await request("/api/session", method: "POST", body: body)
        return box.data
    }

    func deleteSession(_ id: String) async throws {
        _ = try await raw("/api/session/\(id)", method: "DELETE")
    }

    func messages(sessionID: String, limit: Int = 200) async throws -> [Message] {
        let box: DataBox<[Message]> = try await request(
            "/api/session/\(sessionID)/message",
            query: [
                URLQueryItem(name: "order", value: "desc"),
                URLQueryItem(name: "limit", value: String(limit)),
            ]
        )
        return box.data
    }

    func sendPrompt(sessionID: String, text: String, messageID: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["id": messageID, "text": text])
        _ = try await raw("/api/session/\(sessionID)/prompt", method: "POST", body: body)
    }

    func interrupt(sessionID: String) async throws {
        _ = try await raw(
            "/api/session/\(sessionID)/interrupt",
            query: [URLQueryItem(name: "resume", value: "true")],
            method: "POST"
        )
    }

    func isActive(sessionID: String) async -> Bool {
        do {
            let box: ActiveBox = try await request("/api/session/active")
            return box.data[sessionID] != nil
        } catch {
            return false
        }
    }

    struct PairingSession: Decodable {
        var token: String
    }

    /// Eşleştirme kodunu bir oturum jetonuyla değiştirir (`GET /auth/connect/{code}`).
    func pairingSession(code: String) async throws -> PairingSession {
        try await request("/auth/connect/\(code)")
    }

    private func request<T: Decodable>(
        _ path: String,
        query: [URLQueryItem] = [],
        method: String = "GET",
        body: Data? = nil
    ) async throws -> T {
        let data = try await raw(path, query: query, method: method, body: body)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    private func raw(
        _ path: String,
        query: [URLQueryItem] = [],
        method: String = "GET",
        body: Data? = nil
    ) async throws -> Data {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        components.path = path
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !password.isEmpty {
            let token = Data("opencode:\(password)".utf8).base64EncodedString()
            request.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw APIError.http(http.statusCode) }
        return data
    }
}

enum ServerID {
    private static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")

    /// `msg_` + ULID benzeri artan kimlik.
    static func messageID() -> String {
        "msg_" + ascending()
    }

    private static func ascending() -> String {
        var time = UInt64(Date().timeIntervalSince1970 * 1000)
        var chars = Array(repeating: Character("0"), count: 26)
        for index in (0..<10).reversed() {
            chars[index] = alphabet[Int(time & 31)]
            time >>= 5
        }
        for index in 10..<26 {
            chars[index] = alphabet[Int.random(in: 0..<32)]
        }
        return String(chars)
    }
}
