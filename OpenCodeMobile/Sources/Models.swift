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
    struct ContentPart: Decodable, Hashable {
        struct ToolState: Decodable, Hashable {
            struct ErrorInfo: Decodable, Hashable {
                var message: String?
            }

            var status: String?
            var error: ErrorInfo?
            var content: [ToolContent]?
        }

        struct ToolContent: Decodable, Hashable {
            var type: String
            var text: String?
            var mime: String?
            var uri: String?
            var name: String?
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

    var id: String
    var type: String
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
}
