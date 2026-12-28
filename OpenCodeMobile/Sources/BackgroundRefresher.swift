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

    /// Bir oturumun görünen asistan metinlerinin parmak izi.
    /// Araç çağrıları, "düşünüyor", kabuk çalıştırıldı gibi parçalar metin parmak izini
    /// değiştirmez; bu yüzden yalnızca yeni bir asistan cevabı (metin) geldiğinde
    /// bildirim gider.
    static func assistantTextFingerprint(_ parts: [Message.ContentPart]) -> String {
        let texts = parts.filter { $0.type == "text" }.compactMap { $0.text }.filter { !$0.isEmpty }
        guard !texts.isEmpty else { return "" }
        let joined = texts.joined(separator: "\u{1F}")
        // Uzun cevaplarda dizgeyi küçük tutmak için basit bir özet kullanılıyor.
        var hash: UInt64 = 0xCBF29CE484222325
        for byte in joined.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001B3
        }
        return String(hash, radix: 16) + ":" + String(texts.count)
    }

    private static func fingerprintKey(_ sessionID: String) -> String {
        "lastAssistantText." + sessionID
    }

    /// Oturuma görünen bir asistan metni eklendiğinde ve bu yeni metin daha önce
    /// bildirilmediyse true döner. İlk çağrıda başlangıç durumu kaydedilir.
    /// Mesaj kimlikleri araç/durum güncellemeleriyle değişebilir; karşılaştırma
    /// asistan metin içeriği üzerinden yapılır.
    @MainActor
    static func hasNewAssistantMessage(_ client: APIClient, sessionID: String) async -> Bool {
        let defaults = UserDefaults.standard
        let key = fingerprintKey(sessionID)

        // Son birkaç mesajı çek: yeni asistan cevabının METNİ değişti mi?
        // (Düşünüyor/araç çalıştırıldı gibi durum değişiklikleri metin parmak izini
        // değiştirmez; bu yüzden bildirim üretmez.)
        guard let fetched = try? await client.messages(sessionID: sessionID, limit: 8) else {
            return false
        }
        let ordered = Array(fetched.reversed())
        let previousText = defaults.string(forKey: key)
        let textFingerprint = latestAssistantText(ordered)
        defaults.set(textFingerprint, forKey: key)
        guard let previousText, !textFingerprint.isEmpty else { return false }
        return textFingerprint != previousText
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
        }
    }

    /// Son kullanıcı mesajından sonraki asistan parçalarının metin parmak izi.
    static func latestAssistantText(_ messages: [Message]) -> String {
        var parts: [Message.ContentPart] = []
        if let lastUserIndex = messages.lastIndex(where: { $0.type == "user" }), lastUserIndex + 1 < messages.count {
            for message in messages[(lastUserIndex + 1)...] where message.type == "assistant" {
                parts.append(contentsOf: message.content ?? [])
            }
        }
        return assistantTextFingerprint(parts)
    }

    /// Sohbet ekranından çağrılır: seçili oturumun güncel metin parmak izini kaydeder
    /// ki uygulama içinde açık sohbet için bildirim üretilmesin.
    static func rememberSeen(_ messages: [Message], sessionID: String) {
        UserDefaults.standard.set(
            latestAssistantText(messages),
            forKey: fingerprintKey(sessionID)
        )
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

    @MainActor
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

        let openID = defaults.string(forKey: "activeSessionID") ?? ""
        let soundEnabled = defaults.object(forKey: "notificationSound") as? Bool ?? true
        var notified = 0
        for session in fetched where !session.isArchived && session.id != openID {
            if notified >= 3 { break }
            if await BackgroundState.hasNewAssistantMessage(client, sessionID: session.id) {
                AppNotifications.show(title: session.displayTitle, body: "Yeni mesaj", sound: soundEnabled)
                notified += 1
            }
        }
    }
}
