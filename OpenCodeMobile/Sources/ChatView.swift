import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

struct RowOffsetKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]

    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct AssistantGroup: Identifiable {
    let id: String
    var parts: [Message.ContentPart]
    var error: String?
}

enum ChatRow: Identifiable {
    case user(Message)
    case assistant(AssistantGroup)
    case notice(id: String, icon: String, text: String)

    var id: String {
        switch self {
        case .user(let message): return message.id
        case .assistant(let group): return group.id
        case .notice(let id, _, _): return id
        }
    }
}

struct ModelGroup: Identifiable {
    var provider: String
    var models: [ModelInfo]

    var id: String { provider }
}

struct PendingEcho {
    var text: String
    var fileCount: Int
    var sentAt: Date
}

struct PendingAttachment: Identifiable {
    var id = UUID()
    var name: String
    var mime: String
    var data: Data

    var dataURL: String { "data:\(mime);base64,\(data.base64EncodedString())" }
    var byteCount: Int { data.count }
}

struct ChatView: View {
    let session: SessionSummary

    @EnvironmentObject private var serverStore: ServerStore
    @StateObject private var speech = SpeechInput()

    @State private var messages: [Message] = []
    @State private var draft = ""
    @State private var isActive = false
    @State private var isSending = false
    @State private var errorMessage: String?

    @State private var attachments: [PendingAttachment] = []
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showPhotos = false
    @State private var showFileImporter = false
    @State private var isLoadingAttachments = false
    @State private var attachmentProgress = 0.0
    @State private var speechBase = ""

    @State private var models: [ModelInfo] = []
    @State private var selectedModel: ModelInfo?
    @State private var agents: [AgentInfo] = []
    @State private var selectedAgent: AgentInfo?
    @State private var commands: [CommandInfo] = []
    @State private var pendingEcho: PendingEcho?
    @State private var showFileBrowser = false
    @State private var showCamera = false
    @State private var jobs: [JobInfo] = []
    @State private var restoredScroll = false
    @State private var isAtBottom = true
    @State private var scrollTargetID: String?
    @State private var showModelSheet = false
    @AppStorage("appearance") private var appearance = "dark"

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        if messages.isEmpty {
                            Text("Mesaj yok. Aşağıdan bir şey yazın.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 40)
                        }
                        ForEach(Self.rows(from: messages)) { row in
                            Group {
                                switch row {
                                case .user(let message):
                                    UserMessageRow(message: message)
                                case .assistant(let group):
                                    AssistantMessageRow(group: group)
                                case .notice(_, let icon, let text):
                                    NoticeRow(icon: icon, text: text)
                                }
                            }
                            .id(row.id)
                            .background(
                                GeometryReader { geo in
                                    Color.clear.preference(
                                        key: RowOffsetKey.self,
                                        value: [row.id: geo.frame(in: .named("chatScroll")).minY]
                                    )
                                }
                            )
                        }
                        if let pendingEcho {
                            pendingEchoRow(pendingEcho)
                        }
                        if isActive {
                            HStack(spacing: 8) {
                                OpenCodeMark(size: 13)
                                Text(activityText)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textWeak)
                                    .lineLimit(1)
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(AppTheme.textWeak)
                            }
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 20)
                }
                .coordinateSpace(name: "chatScroll")
                .background(AppTheme.canvas)
                .scrollDismissesKeyboard(.interactively)
                .onPreferenceChange(RowOffsetKey.self, perform: handleOffsets)
                .onChange(of: messages, perform: { _ in handleMessagesChanged(proxy) })
                .onAppear {
                    // İlk açılışta içerik yüksekliği sonradan oturunca da en alta in.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { restoreInitialScroll(proxy) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { restoreInitialScroll(proxy) }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !isAtBottom {
                        Button {
                            isAtBottom = true
                            scrollToBottom(proxy)
                        } label: {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppTheme.text)
                                .frame(width: 36, height: 36)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .padding(.trailing, 16)
                        .padding(.bottom, 10)
                    }
                }
            }
            if !jobs.isEmpty {
                jobsStrip
            }
            composer
        }
        .background(AppTheme.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.canvas, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(toolbarScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                SessionTitlePill(title: session.displayTitle, subtitle: sessionSubtitle)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    if let tokenText {
                        Text(tokenText)
                    }
                    Button {
                        Task { await loadCatalog() }
                    } label: {
                        Label("Yenile", systemImage: "arrow.clockwise")
                    }
                    Button {
                        showFileBrowser = true
                    } label: {
                        Label("Dosyalar", systemImage: "folder")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(AppTheme.text)
                }
            }
        }
        .task {
            await loadCatalog()
            await poll()
        }
        .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 4, matching: .any(of: [.images, .videos]))
        .onChange(of: photoItems, perform: loadPhotos)
        .onChange(of: speech.transcript, perform: { value in
            draft = speechBase + value
        })
        .onChange(of: speech.errorMessage, perform: { value in
            if let value {
                errorMessage = value
                speech.errorMessage = nil
            }
        })
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true,
            onCompletion: importFiles
        )
        .alert("Hata", isPresented: errorBinding) {
            Button("Tamam") {}
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear {
            UserDefaults.standard.set(session.id, forKey: "activeSessionID")
        }
        .onDisappear {
            speech.stop()
            UserDefaults.standard.set("", forKey: "activeSessionID")
        }
        .sheet(isPresented: $showFileBrowser) {
            FileBrowserView()
                .environmentObject(serverStore)
        }
        .sheet(isPresented: $showModelSheet) {
            ModelPickerSheet(
                groups: modelGroups,
                selected: selectedModel,
                onSelect: { model in
                    showModelSheet = false
                    select(model)
                }
            )
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(
                onImage: { data in
                    attachments.append(
                        PendingAttachment(
                            name: "kamera-\(attachments.count + 1).jpg",
                            mime: "image/jpeg",
                            data: data
                        )
                    )
                },
                onVideo: { data in
                    let mime = Self.detectMime(data, fallback: "video/quicktime")
                    attachments.append(
                        PendingAttachment(
                            name: "video-\(attachments.count + 1).\(Self.fileExtension(for: mime))",
                            mime: mime,
                            data: data
                        )
                    )
                }
            )
        }
    }

    private var sessionSubtitle: String? {
        guard let url = serverStore.selectedServer?.url else { return nil }
        return url.host
    }

    private var toolbarScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private func pendingEchoRow(_ echo: PendingEcho) -> some View {
        HStack {
            Spacer(minLength: 52)
            VStack(alignment: .trailing, spacing: 4) {
                Text(echo.text)
                    .foregroundStyle(AppTheme.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        AppTheme.userBubble,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .opacity(0.7)
                HStack(spacing: 6) {
                    if echo.fileCount > 0 {
                        Label("\(echo.fileCount) ek", systemImage: "paperclip")
                    }
                    Text("Gönderiliyor…")
                }
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
            }
        }
    }

    // MARK: - Composer

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isLoadingAttachments {
                ProgressView(value: attachmentProgress)
                    .tint(AppTheme.accent)
            }
            if !attachments.isEmpty {
                attachmentChips
            }
            if speech.isRecording {
                listeningBar
            }
            composerBox
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(AppTheme.canvas)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
        }
    }

    private var composerBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            inputField
            HStack(spacing: 8) {
                plusMenu
                modelChip
                Spacer(minLength: 4)
                micButton
                sendButton
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.5)
        )
    }

    private var inputField: some View {
        ZStack(alignment: .topLeading) {
            if draft.isEmpty {
                Text("Mesaj yazın…")
                    .foregroundStyle(AppTheme.textTertiary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 10)
                    .allowsHitTesting(false)
            }
            GrowingTextView(text: $draft, maxHeight: 140)
                .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var attachmentChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(attachments) { attachment in
                    HStack(spacing: 6) {
                        Image(systemName: "paperclip")
                        Text(attachment.name)
                            .lineLimit(1)
                        Button {
                            attachments.removeAll { $0.id == attachment.id }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                    }
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textWeak)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.canvasWeak, in: Capsule())
                }
            }
        }
    }

    private var listeningBar: some View {
        HStack(spacing: 10) {
            Button {
                speech.stop()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.text)
                    .frame(width: 30, height: 30)
                    .background(AppTheme.surface, in: Circle())
            }
            HStack(spacing: 3) {
                ForEach(0..<12, id: \.self) { index in
                    Capsule()
                        .fill(AppTheme.textWeak.opacity(0.7))
                        .frame(width: 3, height: CGFloat(8 + (index % 5) * 3))
                }
            }
            Spacer()
            Button {
                speech.stop()
            } label: {
                Image(systemName: "stop.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.onAccent)
                    .frame(width: 30, height: 30)
                    .background(AppTheme.accent, in: Circle())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.5))
    }

    private var modelChip: some View {
        Button {
            showModelSheet = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "cpu")
                    .font(.caption2)
                Text(selectedModel?.name ?? "Model")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .semibold))
            }
            .foregroundStyle(AppTheme.textWeak)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(AppTheme.canvasWeak, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var plusMenu: some View {
        Menu {
            Section("Ekle") {
                Button {
                    showPhotos = true
                } label: {
                    Label("Fotoğraf veya video", systemImage: "photo")
                }
                Button {
                    showCamera = true
                } label: {
                    Label("Kamera", systemImage: "camera")
                }
                Button {
                    showFileImporter = true
                } label: {
                    Label("Dosya", systemImage: "doc")
                }
            }
            if !agents.isEmpty {
                Section("Ajan") {
                    ForEach(agents) { agent in
                        Button {
                            selectAgent(agent)
                        } label: {
                            if agent.id == selectedAgent?.id {
                                Label(agent.name, systemImage: "checkmark")
                            } else {
                                Text(agent.name)
                            }
                        }
                    }
                }
            }
            Section("Komutlar") {
                if commands.isEmpty {
                    Text("Komut yok")
                } else {
                    ForEach(commands) { command in
                        Button("/" + command.name) {
                            insert("/" + command.name + " ")
                        }
                    }
                }
            }
            Button {
                insert("! ")
            } label: {
                Label("Kabuk komutu", systemImage: "terminal")
            }
            Button {
                showFileBrowser = true
            } label: {
                Label("Dosyalar", systemImage: "folder")
            }
            Button {
                Task { await loadCatalog() }
            } label: {
                Label("Yenile", systemImage: "arrow.clockwise")
            }
        } label: {
            Image(systemName: "plus")
                .font(.body.weight(.medium))
                .foregroundStyle(AppTheme.text)
                .frame(width: 34, height: 34)
                .background(AppTheme.canvasWeak, in: Circle())
        }
        .buttonStyle(.plain)
    }

    private var micButton: some View {
        Button {
            if speech.isRecording {
                speech.stop()
            } else {
                speechBase = draft.isEmpty ? "" : draft + " "
                speech.toggle()
            }
        } label: {
            Image(systemName: speech.isRecording ? "mic.fill" : "mic")
                .font(.body.weight(.medium))
                .foregroundStyle(speech.isRecording ? Color.red : AppTheme.textWeak)
                .frame(width: 34, height: 34)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var sendButton: some View {
        HStack(spacing: 6) {
            if isActive {
                Button(action: stop) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.red, in: Circle())
                }
                .buttonStyle(.plain)
            }
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.onAccent)
                    .frame(width: 36, height: 36)
                    .background(canSend ? AppTheme.accent : AppTheme.surfaceStrong, in: Circle())
            }
            .disabled(!canSend || isSending)
            .buttonStyle(.plain)
        }
    }

    private var jobsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(jobs) { job in
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(AppTheme.textWeak)
                        Image(systemName: job.kind == "shell" ? "terminal" : "person.2")
                            .font(.caption2)
                        Text(jobLabel(job))
                            .font(.caption2)
                            .lineLimit(1)
                        Button {
                            cancel(job)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                    }
                    .foregroundStyle(AppTheme.textWeak)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(AppTheme.canvasWeak, in: Capsule())
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, 4)
    }

    private var modelGroups: [ModelGroup] {
        Dictionary(grouping: models, by: \.providerID)
            .map { provider, values in
                ModelGroup(provider: provider, models: values.sorted { $0.name < $1.name })
            }
            .sorted { $0.provider < $1.provider }
    }

    private var tokenText: String? {
        guard let tokens = messages.last(where: { $0.type == "assistant" })?.tokens else { return nil }
        return Self.formatTokens(tokens.input + tokens.output)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !attachments.isEmpty
    }

    private var activityText: String {
        guard let last = messages.last(where: { $0.type == "assistant" }),
              let part = last.content?.last else {
            return "Düşünüyor…"
        }
        if part.type == "tool" {
            let status = part.state?.status ?? ""
            if status == "running" || status == "pending" {
                return "Çalışıyor: \(part.name ?? "araç")"
            }
            return "Düşünüyor…"
        }
        if part.type == "text", !(part.text ?? "").isEmpty {
            return "Yazıyor…"
        }
        return "Düşünüyor…"
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    private func handleOffsets(_ offsets: [String: CGFloat]) {
        guard let last = Self.rows(from: messages).last?.id, let y = offsets[last] else { return }
        isAtBottom = y < 700
    }

    /// Ekran ilk açıldığında her zaman en son mesaja iner.
    private func restoreInitialScroll(_ proxy: ScrollViewProxy) {
        guard !restoredScroll || scrollTargetID != nil else { return }
        if let target = scrollTargetID {
            proxy.scrollTo(target, anchor: .bottom)
        } else {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    private func handleMessagesChanged(_ proxy: ScrollViewProxy) {
        if !restoredScroll {
            restoredScroll = true
            scrollTargetID = Self.rows(from: messages).last?.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                proxy.scrollTo("bottom", anchor: .bottom)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                    scrollTargetID = nil
                }
            }
            return
        }
        if isAtBottom {
            scrollToBottom(proxy)
        }
    }

    @MainActor
    private func poll() async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }

    @MainActor
    private func refresh() async {
        guard let client = serverStore.client else { return }
        do {
            let fetched = try await client.messages(sessionID: session.id)
            let ordered = Array(fetched.reversed())
            if ordered != messages {
                messages = ordered
            }
            if let echo = pendingEcho {
                let matched = ordered.suffix(5).contains { message in
                    message.type == "user" && (
                        (message.text ?? "") == echo.text
                        || (echo.fileCount > 0 && !(message.files ?? []).isEmpty)
                    )
                }
                if matched || Date().timeIntervalSince(echo.sentAt) > 15 {
                    pendingEcho = nil
                }
            }
            BackgroundState.rememberSeen(ordered, sessionID: session.id)
            BackgroundState.update(
                server: serverStore.selectedServer,
                session: session,
                lastMessageID: ordered.last?.id
            )
        } catch {
            if messages.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
        let active: Bool
        if let client = serverStore.client {
            active = await client.isActive(sessionID: session.id)
        } else {
            active = false
        }
        if active != isActive {
            isActive = active
        }
        if let client = serverStore.client, let fetchedJobs = try? await client.jobs(sessionID: session.id) {
            jobs = fetchedJobs.filter { $0.status == "running" }
        }
    }

    private func cancel(_ job: JobInfo) {
        guard let client = serverStore.client else { return }
        jobs.removeAll { $0.id == job.id }
        Task {
            try? await client.cancelJob(job.id)
        }
    }

    private func jobLabel(_ job: JobInfo) -> String {
        if job.kind == "shell" { return "Kabuk" }
        guard let title = job.title, !title.isEmpty else { return job.kind }
        return title.count > 24 ? String(title.prefix(24)) + "…" : title
    }

    @MainActor
    private func loadCatalog() async {
        guard let client = serverStore.client else { return }

        if let fetched = try? await client.models() {
            models = fetched.filter { $0.enabled }
            if selectedModel == nil, let ref = session.model {
                selectedModel = models.first { $0.modelID == ref.id && $0.providerID == ref.providerID }
            }
            if let selectedModel, let updated = models.first(where: { $0.id == selectedModel.id }) {
                self.selectedModel = updated
            }
            if selectedModel == nil {
                selectedModel = models.first
            }
        }

        if let fetchedAgents = try? await client.agents() {
            agents = fetchedAgents.filter { $0.mode != "subagent" }
            if selectedAgent == nil, let name = session.agent {
                selectedAgent = agents.first { $0.name == name }
            }
            if selectedAgent == nil {
                selectedAgent = agents.first
            }
        }

        if let fetchedCommands = try? await client.commands() {
            commands = fetchedCommands
        }
    }

    private func select(_ model: ModelInfo) {
        guard let client = serverStore.client else { return }
        selectedModel = model
        Task {
            do {
                try await client.switchModel(
                    sessionID: session.id,
                    modelID: model.modelID,
                    providerID: model.providerID,
                    variant: nil
                )
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func selectAgent(_ agent: AgentInfo) {
        guard let client = serverStore.client else { return }
        selectedAgent = agent
        Task {
            do {
                try await client.switchAgent(sessionID: session.id, agent: agent.name)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func insert(_ text: String) {
        if draft.isEmpty || draft.hasSuffix(" ") || draft.hasSuffix("\n") {
            draft += text
        } else {
            draft += " " + text
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!text.isEmpty || !attachments.isEmpty), let client = serverStore.client else { return }
        let outgoing = attachments
        let totalBytes = outgoing.reduce(0) { $0 + $1.byteCount }
        guard totalBytes <= 100_000_000 else {
            errorMessage = "Ekler çok büyük (en fazla 100 MB)."
            return
        }

        draft = ""
        attachments = []
        pendingEcho = PendingEcho(
            text: text.isEmpty ? "Ek gönderildi" : text,
            fileCount: outgoing.count,
            sentAt: Date()
        )
        isSending = true
        Task {
            defer { isSending = false }
            do {
                let files = outgoing.map { ["uri": $0.dataURL, "name": $0.name] }
                try await client.sendPrompt(
                    sessionID: session.id,
                    text: text,
                    messageID: ServerID.messageID(),
                    files: files,
                    delivery: isActive ? "steer" : nil
                )
                isActive = true
                await refresh()
            } catch {
                attachments = outgoing
                errorMessage = error.localizedDescription
            }
        }
    }

    private func stop() {
        guard let client = serverStore.client else { return }
        Task {
            do {
                try await client.interrupt(sessionID: session.id)
                await refresh()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        isLoadingAttachments = true
        attachmentProgress = 0
        Task {
            let total = Double(items.count)
            var done = 0.0
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let videoType = item.supportedContentTypes.first { $0.conforms(to: .movie) }
                    let isVideo = videoType != nil
                    let mime: String
                    if let videoType {
                        mime = videoType.preferredMIMEType ?? Self.detectMime(data, fallback: "video/mp4")
                    } else {
                        mime = Self.detectMime(data, fallback: "image/jpeg")
                    }
                    let prefix = isVideo ? "video" : "foto"
                    attachments.append(
                        PendingAttachment(
                            name: "\(prefix)-\(attachments.count + 1).\(Self.fileExtension(for: mime))",
                            mime: mime,
                            data: data
                        )
                    )
                }
                done += 1
                attachmentProgress = done / total
            }
            isLoadingAttachments = false
            photoItems = []
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), data.count <= 100_000_000 else { continue }
            let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            attachments.append(PendingAttachment(name: url.path, mime: mime, data: data))
        }
    }

    static func formatTokens(_ value: Double) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM token", value / 1_000_000)
        }
        if value >= 1000 {
            return String(format: "%.1fk token", value / 1000)
        }
        return String(format: "%.0f token", value)
    }

    static func detectMime(_ data: Data, fallback: String) -> String {
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
        if data.starts(with: [0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
        if data.count > 12, String(data: data[4..<12], encoding: .ascii)?.hasPrefix("ftyp") == true {
            let brand = String(data: data[8..<12], encoding: .ascii) ?? ""
            if brand.hasPrefix("qt") { return "video/quicktime" }
            if brand.hasPrefix("heic") || brand.hasPrefix("heix") || brand.hasPrefix("mif1") { return "image/heic" }
            // isom, mp41, mp42, avc1, M4V, dash...
            return "video/mp4"
        }
        return fallback
    }

    static func fileExtension(for mime: String) -> String {
        switch mime {
        case "image/png": return "png"
        case "image/heic": return "heic"
        case "video/quicktime": return "mov"
        case "video/mp4": return "mp4"
        case "video/x-m4v": return "m4v"
        default: return mime.hasPrefix("video/") ? "mp4" : "jpg"
        }
    }

    static func rows(from messages: [Message]) -> [ChatRow] {
        var rows: [ChatRow] = []
        var group: AssistantGroup?

        func flush() {
            if let group {
                rows.append(.assistant(group))
            }
            group = nil
        }

        for message in messages {
            switch message.type {
            case "assistant":
                if group == nil {
                    group = AssistantGroup(id: message.id, parts: [], error: nil)
                }
                group?.parts.append(contentsOf: message.content ?? [])
                if let error = message.error?.message {
                    group?.error = error
                }
            case "user":
                flush()
                rows.append(.user(message))
            case "compaction":
                flush()
                rows.append(.notice(
                    id: message.id,
                    icon: "rectangle.compress.vertical",
                    text: message.summary ?? "Bağlam sıkıştırıldı"
                ))
            case "idle":
                if message.outcome == "failed" {
                    flush()
                    rows.append(.notice(
                        id: message.id,
                        icon: "exclamationmark.triangle",
                        text: message.error?.message ?? "Çalışma başarısız oldu"
                    ))
                }
            default:
                continue
            }
        }
        flush()
        return rows
    }
}
