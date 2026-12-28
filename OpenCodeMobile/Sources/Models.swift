import Foundation

struct DataBox<T: Decodable>: Decodable {
    var data: T
}

struct ServerLocation: Decodable {
    var directory: String
}

struct SessionSummary: Decodable, Identifiable, Hashable {
    struct TimeInfo: Decodable, Hashable {
        var created: Double?
        var updated: Double?
        var archived: Double?
    }

    var id: String
    var title: String?
    var time: TimeInfo
    var parentID: String?
    var model: ModelRef?
    var agent: String?

    struct ModelRef: Decodable, Hashable {
        var id: String
        var providerID: String
        var variant: String?
    }

    var isArchived: Bool { time.archived != nil }

    var createdDate: Date? {
        time.created.map { Date(timeIntervalSince1970: $0 / 1000) }
    }

    var updatedDate: Date? {
        time.updated.map { Date(timeIntervalSince1970: $0 / 1000) }
    }

    var displayTitle: String {
        guard let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Yeni oturum"
        }
        return title
    }
}

struct ActiveBox: Decodable {
    struct Entry: Decodable {
        var type: String?
    }

    var data: [String: Entry]
}

struct Message: Decodable, Identifiable, Hashable {
    struct TimeInfo: Decodable, Hashable {
        var created: Double?
        var completed: Double?
    }

    struct ContentPart: Decodable, Hashable {
        struct ToolState: Decodable, Hashable {
            struct ErrorInfo: Decodable, Hashable {
                var message: String?
            }

            var status: String?
            var error: ErrorInfo?
            var content: [ToolContent]?
            var input: ToolInput?

            /// Araç içeriği başarılı ya da hatalı olsa da metin parçaları gösterilebilir.
            var outputText: String? {
                guard let content else { return nil }
                let texts = content.compactMap { $0.type == "text" ? $0.text : nil }
                guard !texts.isEmpty else { return nil }
                return texts.joined(separator: "\n")
            }
        }

        struct ToolContent: Decodable, Hashable {
            var type: String
            var text: String?
            var mime: String?
            var uri: String?
            var name: String?
        }

        /// Araç girdisinden yalnızca gösterim için gereken alanlar; bilinmeyen türler yok sayılır.
        struct ToolInput: Decodable, Hashable {
            var filePath: String?
            var path: String?
            var command: String?
            var description: String?
            var pattern: String?
            var url: String?
            var query: String?

            private enum CodingKeys: String, CodingKey {
                case filePath, path, command, description, pattern, url, query
            }

            init(from decoder: any Decoder) throws {
                guard let container = try? decoder.container(keyedBy: CodingKeys.self) else { return }
                filePath = (try? container.decodeIfPresent(String.self, forKey: .filePath)) ?? nil
                path = (try? container.decodeIfPresent(String.self, forKey: .path)) ?? nil
                command = (try? container.decodeIfPresent(String.self, forKey: .command)) ?? nil
                description = (try? container.decodeIfPresent(String.self, forKey: .description)) ?? nil
                pattern = (try? container.decodeIfPresent(String.self, forKey: .pattern)) ?? nil
                url = (try? container.decodeIfPresent(String.self, forKey: .url)) ?? nil
                query = (try? container.decodeIfPresent(String.self, forKey: .query)) ?? nil
            }
        }

        var type: String
        var id: String?
        var text: String?
        var name: String?
        var mime: String?
        var uri: String?
        var data: String?
        var state: ToolState?

        /// Görsel içeriğin gösterilebilir adresi (data: veya media: veya http).
        var imageURI: String? {
            guard let mime, mime.hasPrefix("image/") else { return nil }
            if let data { return "data:\(mime);base64,\(data)" }
            return uri
        }
    }

    struct ErrorInfo: Decodable, Hashable {
        var message: String?
    }

    struct Tokens: Decodable, Hashable {
        struct Cache: Decodable, Hashable {
            var read: Double
            var write: Double
        }

        var input: Double
        var output: Double
        var reasoning: Double
        var cache: Cache
    }

    struct FileAttachment: Decodable, Hashable {
        struct Source: Decodable, Hashable {
            var type: String
            var uri: String?
        }

        var data: String?
        var uri: String?
        var mime: String?
        var name: String?
        var source: Source?

        /// Gösterilebilir görsel adresi: satır içi baytlar veya sunucu referansı.
        var displayURI: String? {
            guard let mime, mime.hasPrefix("image/") else { return nil }
            if let data { return "data:\(mime);base64,\(data)" }
            return source?.uri ?? uri
        }

        /// Satır içi görselin baytları: base64 gövde veya data: URI.
        var imageData: Data? {
            if let data, let decoded = Data(base64Encoded: data) {
                return decoded
            }
            if let reference = source?.uri ?? uri {
                if reference.hasPrefix("data:"),
                   let comma = reference.firstIndex(of: ","),
                   let decoded = Data(base64Encoded: String(reference[reference.index(after: comma)...])) {
                    return decoded
                }
            }
            return nil
        }
    }

    var id: String
    var type: String
    var time: TimeInfo?
    var text: String?
    var description: String?
    var content: [ContentPart]?
    var error: ErrorInfo?
    var summary: String?
    var status: String?
    var command: String?
    var name: String?
    var outcome: String?
    var tokens: Tokens?
    var files: [FileAttachment]?

    var createdDate: Date? {
        time?.created.map { Date(timeIntervalSince1970: $0 / 1000) }
    }
}

// MARK: - İzin istekleri

struct PermissionRequest: Decodable, Identifiable, Hashable {
    var id: String
    var sessionID: String
    var action: String
    var resources: [String]
    var save: [String]?
    var message: String?

    var actionTitle: String {
        switch action.lowercased() {
        case "bash", "shell": return "Komut çalıştırma"
        case "edit", "write", "patch": return "Dosya düzenleme"
        case "read": return "Dosya okuma"
        case "webfetch", "fetch", "web": return "Web erişimi"
        default: return action.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    var icon: String {
        switch action.lowercased() {
        case "bash", "shell": return "terminal"
        case "edit", "write", "patch": return "pencil"
        case "read": return "doc.text"
        case "webfetch", "fetch", "web": return "globe"
        default: return "hand.raised"
        }
    }
}

struct PermissionListResponse: Decodable {
    var data: [PermissionRequest]
}

enum PermissionDecision: String {
    case once
    case always
    case reject
}

// MARK: - Formlar (sorular)

enum FormValue: Codable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case strings([String])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
            return
        }
        if let value = try? container.decode(Double.self) {
            self = .number(value)
            return
        }
        if let value = try? container.decode([String].self) {
            self = .strings(value)
            return
        }
        if let value = try? container.decode(String.self) {
            self = .string(value)
            return
        }
        throw DecodingError.typeMismatch(
            FormValue.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Desteklenmeyen form değeri")
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .strings(let value): try container.encode(value)
        }
    }

    var stringValue: String? {
        switch self {
        case .string(let value): return value
        case .number(let value):
            if value.rounded() == value, abs(value) < 1e15 {
                return String(Int64(value))
            }
            return String(value)
        case .bool(let value): return value ? "true" : "false"
        case .strings(let value): return value.joined(separator: ", ")
        }
    }

    var numberValue: Double? {
        switch self {
        case .number(let value): return value
        case .string(let value): return Double(value.replacingOccurrences(of: ",", with: "."))
        default: return nil
        }
    }

    var boolValue: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    var stringsValue: [String]? {
        if case .strings(let value) = self { return value }
        return nil
    }

    var isEmpty: Bool {
        switch self {
        case .string(let value): return value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .strings(let value): return value.isEmpty
        default: return false
        }
    }

    /// Sunucuya gönderilecek ham JSON değeri.
    func jsonValue(isInteger: Bool = false) -> Any {
        switch self {
        case .string(let value): return value
        case .number(let value):
            if isInteger, value.rounded() == value { return Int64(value) }
            return value
        case .bool(let value): return value
        case .strings(let value): return value
        }
    }
}

struct FormOption: Decodable, Identifiable, Hashable {
    var value: String
    var label: String?
    var description: String?

    var id: String { value }
    var displayLabel: String {
        guard let label, !label.isEmpty else { return value }
        return label
    }
}

struct FormWhen: Decodable, Hashable {
    var key: String
    var op: String
    var value: FormValue
}

struct FormField: Decodable, Identifiable, Hashable {
    var key: String
    var type: String
    var title: String?
    var description: String?
    var required: Bool?
    var hidden: Bool?
    var when: [FormWhen]?
    var placeholder: String?
    var format: String?
    var options: [FormOption]?
    var custom: Bool?
    var minLength: Int?
    var maxLength: Int?
    var pattern: String?
    var minItems: Int?
    var maxItems: Int?
    var minimum: Double?
    var maximum: Double?
    var url: String?
    var defaultValue: FormValue?

    var id: String { key }
    var displayTitle: String {
        guard let title, !title.isEmpty else { return key }
        return title
    }

    private enum CodingKeys: String, CodingKey {
        case key, type, title, description, required, hidden, when, placeholder, format
        case options, custom, minLength, maxLength, pattern, minItems, maxItems
        case minimum, maximum, url
        case defaultValue = "default"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = (try? container.decode(String.self, forKey: .key)) ?? ""
        type = (try? container.decode(String.self, forKey: .type)) ?? "string"
        title = try? container.decodeIfPresent(String.self, forKey: .title)
        description = try? container.decodeIfPresent(String.self, forKey: .description)
        required = try? container.decodeIfPresent(Bool.self, forKey: .required)
        hidden = try? container.decodeIfPresent(Bool.self, forKey: .hidden)
        when = try? container.decodeIfPresent([FormWhen].self, forKey: .when)
        placeholder = try? container.decodeIfPresent(String.self, forKey: .placeholder)
        format = try? container.decodeIfPresent(String.self, forKey: .format)
        options = try? container.decodeIfPresent([FormOption].self, forKey: .options)
        custom = try? container.decodeIfPresent(Bool.self, forKey: .custom)
        minLength = try? container.decodeIfPresent(Int.self, forKey: .minLength)
        maxLength = try? container.decodeIfPresent(Int.self, forKey: .maxLength)
        pattern = try? container.decodeIfPresent(String.self, forKey: .pattern)
        minItems = try? container.decodeIfPresent(Int.self, forKey: .minItems)
        maxItems = try? container.decodeIfPresent(Int.self, forKey: .maxItems)
        minimum = try? container.decodeIfPresent(Double.self, forKey: .minimum)
        maximum = try? container.decodeIfPresent(Double.self, forKey: .maximum)
        url = try? container.decodeIfPresent(String.self, forKey: .url)
        defaultValue = try? container.decodeIfPresent(FormValue.self, forKey: .defaultValue)
    }
}

struct FormInfo: Decodable, Identifiable, Hashable {
    var id: String
    var sessionID: String
    var title: String
    var fields: [FormField]

    var visibleFieldCount: Int {
        fields.filter { $0.hidden != true }.count
    }
}
