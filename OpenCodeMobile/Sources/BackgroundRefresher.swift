import BackgroundTasks
import Foundation

enum BackgroundState {
    static let serverURLKey = "bg.serverURL"
    static let passwordKey = "bg.password"
    static let sessionIDKey = "bg.sessionID"
    static let sessionTitleKey = "bg.sessionTitle"
    static let lastMessageIDKey = "bg.lastMessageID"
    static let sessionStampsKey = "bg.sessionStamps"

    static func storeServer(_ server: SavedServer?) {
        guard let server, let url = server.url else { return }
        let defaults = UserDefaults.standard
        defaults.set(url.absoluteString, forKey: serverURLKey)
        defaults.set(server.password, forKey: passwordKey)
    }

    static func storeSessionStamps(_ sessions: [SessionSummary]) {
        var stamps: [String: Double] = [:]
        for session in sessions {
            if let updated = session.time.updated {
                stamps[session.id] = updated
            }
        }
        UserDefaults.standard.set(stamps, forKey: sessionStampsKey)
    }

    /// Son mesaj kimliği değiştiyse VE yeni mesaj bir asistana aitse true.
    /// Durum değişiklikleri (düşünüyor, kabuk çalışıyor vb.) yeni mesaj üretmez.
    static func hasNewAssistantMessage(_ client: APIClient, sessionID: String) async -> Bool {
        guard let fetched = try? await client.messages(sessionID: sessionID, limit: 5),
              let newest = fetched.first else {
            return false
        }
        let key = "lastMessage." + sessionID
        let stored = UserDefaults.standard.string(forKey: key)
        UserDefaults.standard.set(newest.id, forKey: key)
        guard let stored else { return false }
        return newest.id != stored && newest.type == "assistant"
    }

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
            if let session {
                defaults.set(lastMessageID, forKey: "lastMessage." + session.id)
            }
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
              let url = URL(string: raw) else {
            return
        }
        let client = APIClient(
            baseURL: url,
            password: defaults.string(forKey: BackgroundState.passwordKey) ?? ""
        )
        guard let fetched = try? await client.sessions() else { return }

        let known = defaults.dictionary(forKey: BackgroundState.sessionStampsKey) as? [String: Double] ?? [:]
        var updated = known
        var notified = 0

        for session in fetched where !session.isArchived {
            guard let stamp = session.time.updated else { continue }
            if let old = known[session.id], stamp > old + 1 {
                if await BackgroundState.hasNewAssistantMessage(client, sessionID: session.id), notified < 3 {
                    AppNotifications.show(title: session.displayTitle, body: "Yeni mesaj", sound: true)
                    notified += 1
                }
            }
            updated[session.id] = stamp
        }
        defaults.set(updated, forKey: BackgroundState.sessionStampsKey)
    }
}
