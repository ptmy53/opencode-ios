import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case http(Int)
    case decoding
    case network(String)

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
            if code == 403 {
                return "Bu işlem için sunucu izni yok (HTTP 403)."
            }
            if code == 404 {
                return "İstenen kaynak sunucuda bulunamadı (HTTP 404)."
            }
            return "Sunucu HTTP \(code) döndürdü."
        case .decoding:
            return "Sunucu yanıtı okunamadı."
        case .network(let detail):
            return detail.isEmpty ? "Sunucuya bağlanılamadı." : detail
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

    func sendPrompt(
        sessionID: String,
        text: String,
        messageID: String,
        files: [[String: String]] = [],
        delivery: String? = nil
    ) async throws {
        var payload: [String: Any] = ["id": messageID, "text": text]
        if !files.isEmpty { payload["files"] = files }
        if let delivery { payload["delivery"] = delivery }
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await raw("/api/session/\(sessionID)/prompt", method: "POST", body: body)
    }

    func jobs(sessionID: String) async throws -> [JobInfo] {
        let box: DataBox<[JobInfo]> = try await request(
            "/api/experimental/job",
            query: [
                URLQueryItem(name: "sessionID", value: sessionID),
                URLQueryItem(name: "descendants", value: "true"),
            ]
        )
        return box.data
    }

    func cancelJob(_ id: String) async throws {
        _ = try await raw("/api/experimental/job/\(id)/cancel", method: "POST")
    }

    /// `media:<hash>` referanslı görselin baytları.
    func media(hash: String) async throws -> Data {
        try await raw("/api/experimental/media/\(hash)")
    }

    func models() async throws -> [ModelInfo] {
        let box: DataBox<[ModelInfo]> = try await request("/api/model")
        return box.data
    }

    func listDirectory(_ path: String?) async throws -> DirectoryListing {
        var query: [URLQueryItem] = []
        if let path {
            query.append(URLQueryItem(name: "path", value: path))
        }
        return try await request("/api/fs/list", query: query)
    }

    /// Dosyayı sunucudan indirir: klasörü location, adı göreli yol olarak verir.
    func readFile(path: String) async throws -> Data {
        let parent = (path as NSString).deletingLastPathComponent
        let name = (path as NSString).lastPathComponent
        return try await raw(
            "/api/fs/read/\(name)",
            query: [URLQueryItem(name: "location[directory]", value: parent)]
        )
    }

    func switchModel(sessionID: String, modelID: String, providerID: String, variant: String?) async throws {
        var model: [String: Any] = ["id": modelID, "providerID": providerID]
        if let variant, !variant.isEmpty { model["variant"] = variant }
        let body = try JSONSerialization.data(withJSONObject: ["model": model])
        _ = try await raw("/api/session/\(sessionID)/model", method: "POST", body: body)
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

    func activeSessions() async throws -> Set<String> {
        let box: ActiveBox = try await request("/api/session/active")
        return Set(box.data.keys)
    }

    func commands() async throws -> [CommandInfo] {
        let box: DataBox<[CommandInfo]> = try await request("/api/command")
        return box.data
    }

    func agents() async throws -> [AgentInfo] {
        let box: DataBox<[AgentInfo]> = try await request("/api/agent")
        return box.data.filter { $0.hidden != true }
    }

    func switchAgent(sessionID: String, agent: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["agent": agent])
        _ = try await raw("/api/session/\(sessionID)/agent", method: "POST", body: body)
    }

    struct PairingSession: Decodable {
        var token: String
    }

    /// Eşleştirme kodunu bir oturum jetonuyla değiştirir (`GET /auth/connect/{code}`).
    func pairingSession(code: String) async throws -> PairingSession {
        try await request("/auth/connect/\(code)")
    }

    // MARK: - İzin istekleri

    /// Oturumda yanıt bekleyen izin istekleri.
    func permissions(sessionID: String) async throws -> [PermissionRequest] {
        let box: DataBox<[PermissionRequest]> = try await request("/api/session/\(sessionID)/permission")
        return box.data
    }

    /// Sunucudaki tüm yanıt bekleyen izin istekleri (oturum listesinde rozet için).
    func pendingPermissions() async throws -> [PermissionRequest] {
        let box: PermissionListResponse = try await request("/api/permission/request")
        return box.data
    }

    func replyPermission(
        sessionID: String,
        requestID: String,
        decision: PermissionDecision,
        message: String? = nil
    ) async throws {
        var payload: [String: Any] = ["decision": decision.rawValue]
        if let message, !message.isEmpty { payload["message"] = message }
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await raw(
            "/api/session/\(sessionID)/permission/\(requestID)/reply",
            method: "POST",
            body: body
        )
    }

    // MARK: - Formlar (kullanıcıya sorulan sorular)

    func forms(sessionID: String) async throws -> [FormInfo] {
        let box: DataBox<[FormInfo]> = try await request("/api/session/\(sessionID)/form")
        return box.data
    }

    func replyForm(sessionID: String, formID: String, answer: [String: Any]) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["answer": answer])
        _ = try await raw(
            "/api/session/\(sessionID)/form/\(formID)/reply",
            method: "POST",
            body: body
        )
    }

    func cancelForm(sessionID: String, formID: String, message: String? = nil) async throws {
        var query: [URLQueryItem] = []
        if let message, !message.isEmpty {
            query.append(URLQueryItem(name: "message", value: message))
        }
        _ = try await raw("/api/session/\(sessionID)/form/\(formID)", query: query, method: "DELETE")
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

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
                throw APIError.network("Sunucuya bağlanılamadı. Adresi ve aynı ağda olduğunuzu kontrol edin.")
            case .timedOut:
                throw APIError.network("Sunucu yanıt vermedi (zaman aşımı).")
            case .notConnectedToInternet:
                throw APIError.network("İnternet bağlantısı yok.")
            case .networkConnectionLost:
                throw APIError.network("Bağlantı kesildi.")
            default:
                throw APIError.network(error.localizedDescription)
            }
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw APIError.http(http.statusCode) }
        return data
    }
}

struct ModelInfo: Decodable, Identifiable {
    struct Variant: Decodable {
        var id: String
    }

    var catalogID: String?
    var modelID: String
    var providerID: String
    var name: String
    var enabled: Bool
    var status: String
    var variants: [Variant]?

    var id: String { catalogID ?? "\(providerID)/\(modelID)" }

    private enum CodingKeys: String, CodingKey {
        case catalogID = "id"
        case modelID, providerID, name, enabled, status, variants
    }
}

struct AgentInfo: Decodable, Identifiable {
    var name: String
    var mode: String?
    var hidden: Bool?

    var id: String { name }
}

struct CommandInfo: Decodable, Identifiable {
    var name: String
    var description: String?

    var id: String { name }
}

struct DirectoryEntry: Decodable, Identifiable, Hashable {
    var path: String
    var type: String

    var id: String { path }
    var isDirectory: Bool { type == "directory" }
    var name: String { (path as NSString).lastPathComponent }
}

struct DirectoryListing: Decodable {
    struct Location: Decodable {
        var directory: String
    }

    var location: Location
    var data: [DirectoryEntry]
}

struct JobInfo: Decodable, Identifiable, Hashable {
    var id: String
    var kind: String
    var sessionID: String
    var status: String
    var title: String?
    var childSessionID: String?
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
