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
    var notified = false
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
    @State private var scrollTargetID: String?
    @State private var isAtBottom = true
    @State private var restoredScroll = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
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
                                ProgressView()
                                    .controlSize(.small)
                                Text(activityText)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textWeak)
                                    .lineLimit(1)
                            }
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .coordinateSpace(name: "chatScroll")
                .background(AppTheme.canvas)
                .scrollDismissesKeyboard(.interactively)
                .simultaneousGesture(TapGesture().onEnded { hideKeyboard() })
                .onPreferenceChange(RowOffsetKey.self, perform: handleOffsets)
                .onChange(of: messages, perform: { _ in handleMessagesChanged(proxy) })
                .onAppear {
                    // İlk açılışta ve içerik yüksekliği sonradan oturunca en alta in.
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
                        .padding(.bottom, 8)
                    }
                }
            }
            if !jobs.isEmpty {
                jobsStrip
            }
            composer
        }
        .background(AppTheme.canvas)
        .navigationTitle(session.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.canvas, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let tokenText {
                    Text(tokenText)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.textWeak)
                }
            }
        }
        .task {
            await loadCatalog()
            await poll()
        }
        .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 4, matching: .images)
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
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                attachments.append(
                    PendingAttachment(
                        name: "kamera-\(attachments.count + 1).jpg",
                        mime: "image/jpeg",
                        data: data
                    )
                )
            }
        }
    }

    private func pendingEchoRow(_ echo: PendingEcho) -> some View {
        HStack {
            Spacer(minLength: 48)
            VStack(alignment: .trailing, spacing: 4) {
                Text(echo.text)
                    .foregroundStyle(AppTheme.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        AppTheme.userBubble,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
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

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isLoadingAttachments {
                ProgressView(value: attachmentProgress)
                    .tint(AppTheme.accent)
            }

            catalogBar

            HStack(alignment: .bottom, spacing: 8) {
                paperclip
                inputField
                micButton
                sendButton
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(AppTheme.canvas)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
        }
    }

    private var catalogBar: some View {
        HStack(spacing: 8) {
            modelMenu
            if !agents.isEmpty {
                agentMenu
            }
            Spacer(minLength: 0)
            plusMenu
        }
    }

    private var modelMenu: some View {
        Menu {
            if models.isEmpty {
                Text("Model bulunamadı")
            } else {
                ForEach(modelGroups) { group in
                    Section(group.provider) {
                        ForEach(group.models) { model in
                            Button {
                                select(model)
                            } label: {
                                if model.id == selectedModel?.id {
                                    Label(model.name, systemImage: "checkmark")
                                } else {
                                    Text(model.name)
                                }
                            }
                        }
                    }
                }
            }
            Divider()
            Button {
                Task { await loadCatalog() }
            } label: {
                Label("Modelleri yenile", systemImage: "arrow.clockwise")
            }
        } label: {
            chip(icon: "cpu", title: selectedModel?.name ?? "Model", showsChevron: true)
        }
    }

    private var agentMenu: some View {
        Menu {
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
        } label: {
            chip(icon: "person.crop.square", title: selectedAgent?.name ?? "Ajan", showsChevron: true)
        }
    }

    private var plusMenu: some View {
        Menu {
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
        } label: {
            Image(systemName: "plus")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textWeak)
                .frame(width: 28, height: 28)
                .background(AppTheme.canvasWeak, in: Circle())
        }
    }

    private func chip(icon: String, title: String, showsChevron: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
            Text(title)
                .lineLimit(1)
            if showsChevron {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9))
            }
        }
        .font(.caption)
        .foregroundStyle(AppTheme.textWeak)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppTheme.canvasWeak, in: Capsule())
    }

    private var paperclip: some View {
        Menu {
            Button {
                showPhotos = true
            } label: {
                Label("Fotoğraf", systemImage: "photo")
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
            if !attachments.isEmpty {
                Divider()
                Section("Ekler") {
                    ForEach(attachments) { attachment in
                        Button(role: .destructive) {
                            attachments.removeAll { $0.id == attachment.id }
                        } label: {
                            Label(attachment.name, systemImage: "xmark.circle")
                        }
                    }
                    Button(role: .destructive) {
                        attachments.removeAll()
                    } label: {
                        Label("Tümünü temizle", systemImage: "trash")
                    }
                }
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "paperclip")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.textWeak)
                    .frame(width: 30, height: 38)
                if !attachments.isEmpty {
                    Text("\(attachments.count)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(AppTheme.canvas)
                        .padding(3)
                        .background(AppTheme.accent, in: Circle())
                        .offset(x: 4, y: 2)
                }
            }
        }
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
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(speech.isRecording ? Color.red : AppTheme.textWeak)
                .frame(width: 30, height: 38)
        }
    }

    private var inputField: some View {
        TextField("Mesaj yazın…", text: $draft, axis: .vertical)
            .lineLimit(1...6)
            .textFieldStyle(.plain)
            .foregroundStyle(AppTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                AppTheme.canvasWeak,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(AppTheme.border.opacity(0.4))
            )
            .frame(maxHeight: 140)
    }

    @ViewBuilder
    private var sendButton: some View {
        HStack(spacing: 6) {
            Button(action: send) {
                Image(systemName: isActive ? "arrow.up.message" : "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppTheme.canvas)
                    .frame(width: 38, height: 38)
                    .background(canSend ? AppTheme.accent : AppTheme.textTertiary, in: Circle())
            }
            .disabled(!canSend || isSending)

            if isActive {
                Button(action: stop) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.red, in: Circle())
                }
            }
        }
    }

    private var jobsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(jobs) { job in
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.mini)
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

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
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
            // Liste ilk yüksekliklerini alsın diye bir sonraki döngüde kaydır.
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
        guard totalBytes <= 12_000_000 else {
            errorMessage = "Ekler çok büyük (en fazla 12 MB)."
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
                    let mime = Self.detectMime(data, fallback: "image/jpeg")
                    attachments.append(
                        PendingAttachment(
                            name: "foto-\(attachments.count + 1).\(Self.fileExtension(for: mime))",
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
            guard let data = try? Data(contentsOf: url), data.count <= 8_000_000 else { continue }
            let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            attachments.append(PendingAttachment(name: url.lastPathComponent, mime: mime, data: data))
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
            return "image/heic"
        }
        return fallback
    }

    static func fileExtension(for mime: String) -> String {
        switch mime {
        case "image/png": return "png"
        case "image/heic": return "heic"
        default: return "jpg"
        }
    }

    static func rows(from messages: [Message], notified: Set<String> = []) -> [ChatRow] {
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
                if notified.contains(message.id) {
                    group?.notified = true
                }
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
