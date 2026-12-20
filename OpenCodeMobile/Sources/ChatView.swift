import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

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

    @State private var messages: [Message] = []
    @State private var draft = ""
    @State private var isActive = false
    @State private var isSending = false
    @State private var errorMessage: String?

    @State private var attachments: [PendingAttachment] = []
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showPhotos = false
    @State private var showFileImporter = false

    @State private var models: [ModelInfo] = []
    @State private var selectedModel: ModelInfo?

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if messages.isEmpty {
                            Text("Mesaj yok. Aşağıdan bir şey yazın.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 40)
                        }
                        ForEach(Self.rows(from: messages)) { row in
                            switch row {
                            case .user(let message):
                                UserMessageRow(message: message)
                            case .assistant(let group):
                                AssistantMessageRow(group: group)
                            case .notice(_, let icon, let text):
                                NoticeRow(icon: icon, text: text)
                            }
                        }
                        if isActive {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("OpenCode çalışıyor…")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textWeak)
                            }
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .background(AppTheme.canvas)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages, perform: { _ in scrollToBottom(proxy) })
                .onChange(of: isActive, perform: { _ in scrollToBottom(proxy) })
            }
            composer
        }
        .background(AppTheme.canvas)
        .navigationTitle(session.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadModels()
            await poll()
        }
        .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 4, matching: .images)
        .onChange(of: photoItems, perform: loadPhotos)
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
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            modelBar

            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(attachments) { attachment in
                            HStack(spacing: 6) {
                                Image(systemName: attachment.mime.hasPrefix("image/") ? "photo" : "doc")
                                    .font(.caption2)
                                Text(attachment.name)
                                    .font(.caption2)
                                    .lineLimit(1)
                                Button {
                                    attachments.removeAll { $0.id == attachment.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption2)
                                }
                                .buttonStyle(.plain)
                            }
                            .foregroundStyle(AppTheme.text)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(AppTheme.canvasWeak, in: Capsule())
                            .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.4)))
                        }
                    }
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                paperclip
                inputField
                sendButton
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(AppTheme.canvas)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
        }
    }

    private var modelBar: some View {
        HStack {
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
                    Task { await loadModels() }
                } label: {
                    Label("Modelleri yenile", systemImage: "arrow.clockwise")
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "cpu")
                    Text(selectedModel?.name ?? "Model")
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9))
                }
                .font(.caption)
                .foregroundStyle(AppTheme.textWeak)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.canvasWeak, in: Capsule())
            }
            Spacer(minLength: 0)
        }
    }

    private var paperclip: some View {
        Menu {
            Button {
                showPhotos = true
            } label: {
                Label("Fotoğraf", systemImage: "photo")
            }
            Button {
                showFileImporter = true
            } label: {
                Label("Dosya", systemImage: "doc")
            }
        } label: {
            Image(systemName: "paperclip")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(AppTheme.textWeak)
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
    }

    @ViewBuilder
    private var sendButton: some View {
        if isActive {
            Button(action: stop) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.red, in: Circle())
            }
        } else {
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppTheme.canvas)
                    .frame(width: 38, height: 38)
                    .background(canSend ? AppTheme.accent : AppTheme.textTertiary, in: Circle())
            }
            .disabled(!canSend || isSending)
        }
    }

    private var modelGroups: [ModelGroup] {
        Dictionary(grouping: models, by: \.providerID)
            .map { provider, values in
                ModelGroup(provider: provider, models: values.sorted { $0.name < $1.name })
            }
            .sorted { $0.provider < $1.provider }
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !attachments.isEmpty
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
    }

    @MainActor
    private func loadModels() async {
        guard let client = serverStore.client else { return }
        guard let fetched = try? await client.models() else { return }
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
        isSending = true
        Task {
            defer { isSending = false }
            do {
                let files = outgoing.map { ["uri": $0.dataURL, "name": $0.name] }
                try await client.sendPrompt(
                    sessionID: session.id,
                    text: text,
                    messageID: ServerID.messageID(),
                    files: files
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
        Task {
            for item in items {
                guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
                let mime = Self.detectMime(data, fallback: "image/jpeg")
                attachments.append(
                    PendingAttachment(
                        name: "foto-\(attachments.count + 1).\(Self.fileExtension(for: mime))",
                        mime: mime,
                        data: data
                    )
                )
            }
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
