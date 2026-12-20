import BackgroundTasks
import Foundation

enum BackgroundState {
    static let serverURLKey = "bg.serverURL"
    static let passwordKey = "bg.password"
    static let sessionIDKey = "bg.sessionID"
    static let sessionTitleKey = "bg.sessionTitle"
    static let lastMessageIDKey = "bg.lastMessageID"

    static func update(server: SavedServer?, session: SessionSummary?, lastMessageID: String?) {
        let defaults = UserDefaults.standard
        if let server, let url = server.url {
            defaults.set(url.absoluteString, forKey: serverURLKey)
            defaults.set(server.password, forKey: passwordKey)
        }
        if let session {
            defaults.set(session.id, forKey: sessionIDKey)
            defaults.set(session.displayTitle, forKey: sessionTitleKey)
        }
        if let lastMessageID {
            defaults.set(lastMessageID, forKey: lastMessageIDKey)
        }
    }
}

/// iOS arka planda sürekli çalışmaya izin vermez; bu görev sistemin uygun
/// gördüğü anlarda kısa bir kontrol yapar (gerçek zamanlı push değildir).
enum BackgroundRefresher {
    static let taskID = "io.github.ptmy53.opencode.refresh"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskID, using: nil) { task in
            handle(task)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 5 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(_ task: BGTask) {
        schedule()
        let work = Task {
            defer { task.setTaskCompleted(success: true) }
            await checkForNewMessages()
        }
        task.expirationHandler = {
            work.cancel()
        }
    }

    private static func checkForNewMessages() async {
        let defaults = UserDefaults.standard
        guard let raw = defaults.string(forKey: BackgroundState.serverURLKey),
              let url = URL(string: raw),
              let sessionID = defaults.string(forKey: BackgroundState.sessionIDKey) else {
            return
        }
        let client = APIClient(
            baseURL: url,
            password: defaults.string(forKey: BackgroundState.passwordKey) ?? ""
        )
        guard let fetched = try? await client.messages(sessionID: sessionID, limit: 20) else { return }
        let ordered = Array(fetched.reversed())
        guard let newest = ordered.last, newest.type == "assistant" else { return }
        let lastSeen = defaults.string(forKey: BackgroundState.lastMessageIDKey)
        guard newest.id != lastSeen else { return }
        defaults.set(newest.id, forKey: BackgroundState.lastMessageIDKey)

        let text = newest.content?
            .compactMap(\.text)
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else { return }

        AppNotifications.show(
            title: defaults.string(forKey: BackgroundState.sessionTitleKey) ?? "OpenCode",
            body: String(text.prefix(180)),
            sound: true
        )
    }
}
