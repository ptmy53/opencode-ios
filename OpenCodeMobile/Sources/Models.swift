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
        }

        var type: String
        var id: String?
        var text: String?
        var name: String?
        var state: ToolState?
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
}
