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
    case day(id: String, text: String)
    case user(Message)
    case assistant(AssistantGroup)
    case notice(id: String, icon: String, text: String)

    var id: String {
        switch self {
        case .day(let id, _): return id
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

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
    }
}

private struct QuickPrompt: Identifiable {
    let id = UUID()
    let icon: String
    let text: String
}

private struct AttachmentPreview: View {
    let attachment: PendingAttachment
    let onRemove: () -> Void
    @State private var thumbnail: UIImage?

    private var isImage: Bool { attachment.mime.hasPrefix("image/") }

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            AppTheme.canvasWeak
                            Image(systemName: iconName)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                }
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(AppTheme.border.opacity(0.6), lineWidth: 0.6)
                )

                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Color.black.opacity(0.72), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
                .offset(x: 5, y: -5)
                .accessibilityLabel("Eki kaldır")
            }
            .padding(.top, 4)
            .padding(.trailing, 4)

            Text(attachment.name)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(AppTheme.textWeak)
                .lineLimit(1)
                .frame(width: 64)
            Text(attachment.sizeText)
                .font(.system(size: 8))
                .foregroundStyle(AppTheme.textTertiary)
        }
        .onAppear {
            guard isImage, thumbnail == nil else { return }
            let key = "attach-\(attachment.data.count)-\(attachment.data.hashValue)"
            if let cached = ImageCache.image(for: key) {
                thumbnail = cached
            } else if let decoded = UIImage(data: attachment.data) {
                ImageCache.store(decoded, for: key)
                thumbnail = decoded
            }
        }
    }

    private var iconName: String {
        if attachment.mime.hasPrefix("video/") { return "video.fill" }
        if attachment.mime.hasPrefix("audio/") { return "waveform" }
        if attachment.mime.hasPrefix("image/") { return "photo" }
        return "doc.fill"
    }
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
    @State private var hasLoadedOnce = false
    @State private var didReportLoadError = false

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
    @State private var permissions: [PermissionRequest] = []
    @State private var forms: [FormInfo] = []
    @State private var busyPermissionID: String?
    @State private var activeForm: FormInfo?
    @AppStorage("appearance") private var appearance = "dark"

    private static let quickPrompts: [QuickPrompt] = [
        QuickPrompt(icon: "text.alignleft", text: "Bu projeyi kısaca özetle"),
        QuickPrompt(icon: "clock.arrow.circlepath", text: "Son değişiklikleri anlat"),
        QuickPrompt(icon: "lightbulb", text: "Bir sonraki adım için öneri ver"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if messages.isEmpty && pendingEcho == nil {
                            if hasLoadedOnce {
                                emptyConversationView
                            } else {
                                ProgressView()
                                    .tint(AppTheme.textWeak)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 120)
                            }
                        } else {
                            ForEach(Self.rows(from: messages)) { row in
                                rowView(row)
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
                        }
                        if isActive {
                            activityCard
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
                    .padding(.bottom, 20)
                }
                .coordinateSpace(name: "chatScroll")
                .scrollDismissesKeyboard(.interactively)
                .onPreferenceChange(RowOffsetKey.self, perform: handleOffsets)
                .onChange(of: messages, perform: { _ in handleMessagesChanged(proxy) })
                .onAppear {
                    // İlk açılışta içerik yüksekliği sonradan oturunca da en alta in.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { restoreInitialScroll(proxy) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { restoreInitialScroll(proxy) }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !isAtBottom && !messages.isEmpty {
                        Button {
                            isAtBottom = true
                            scrollToBottom(proxy)
                        } label: {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(AppTheme.text)
                                .frame(width: 38, height: 38)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6))
                                .shadow(color: AppTheme.shadow, radius: 8, x: 0, y: 3)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .padding(.trailing, 14)
                        .padding(.bottom, 12)
                        .accessibilityLabel("En alta in")
                    }
                }
            }
            bottomDock
        }
        .background(AppBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.canvas, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(toolbarScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                SessionTitlePill(title: session.displayTitle, subtitle: sessionSubtitle, isActive: isActive)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                overflowMenu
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
            .environmentObject(serverStore)
        }
        .sheet(item: $activeForm) { form in
            FormSheet(
                form: form,
                onSubmit: { answer in
                    guard let client = serverStore.client else { return }
                    try await client.replyForm(sessionID: session.id, formID: form.id, answer: answer)
                    forms.removeAll { $0.id == form.id }
                    activeForm = nil
                    await refresh()
                },
                onCancel: {
                    if let client = serverStore.client {
                        try? await client.cancelForm(
                            sessionID: session.id,
                            formID: form.id,
                            message: "Kullanıcı vazgeçti"
                        )
                    }
                    forms.removeAll { $0.id == form.id }
                    activeForm = nil
                }
            )
            .environmentObject(serverStore)
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(
                onImage: { data in
                    addCameraData(data, defaultName: "kamera-\(attachments.count + 1).jpg", fallbackMime: "image/jpeg")
                },
                onVideo: { data in
                    let mime = Self.detectMime(data, fallback: "video/quicktime")
                    addCameraData(
                        data,
                        defaultName: "video-\(attachments.count + 1).\(Self.fileExtension(for: mime))",
                        fallbackMime: mime
                    )
                }
            )
        }
    }

    // MARK: - Satırlar

    @ViewBuilder
    private func rowView(_ row: ChatRow) -> some View {
        switch row {
        case .day(_, let text):
            ChatDaySeparator(text: text)
        case .user(let message):
            UserMessageRow(message: message)
        case .assistant(let group):
            AssistantMessageRow(group: group)
        case .notice(_, let icon, let text):
            NoticeRow(icon: icon, text: text)
        }
    }

    private var emptyConversationView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(0.12))
                    .frame(width: 86, height: 86)
                Circle()
                    .strokeBorder(AppTheme.accent.opacity(0.28), lineWidth: 1)
                    .frame(width: 86, height: 86)
                OpenCodeMark(size: 34)
            }
            VStack(spacing: 6) {
                Text("Sohbeti başlat")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.text)
                Text("Bir soru sor, kod yazdır veya dosya ekle.\nOpenCode bilgisayarındaki projede çalışır.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textWeak)
                    .multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "Öneriler")
                ForEach(Self.quickPrompts) { prompt in
                    Button {
                        draft = prompt.text
                        Haptics.tap()
                    } label: {
                        HStack(spacing: 10) {
                            IconBadge(icon: prompt.icon, tint: AppTheme.accent, size: 30)
                            Text(prompt.text)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.text)
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.left")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .cardSurface(cornerRadius: 14)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
        .padding(.bottom, 10)
    }

    private var activityCard: some View {
        HStack(spacing: 9) {
            OpenCodeMark(size: 13)
            TypingDots(color: AppTheme.accent)
            Text(activityText)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textWeak)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.accent.opacity(0.25), lineWidth: 0.7)
        )
        .shadow(color: AppTheme.softShadow, radius: 6, x: 0, y: 2)
    }

    private var pendingEchoRow: some View {
        Group {
            if let echo = pendingEcho {
                HStack {
                    Spacer(minLength: 52)
                    VStack(alignment: .trailing, spacing: 4) {
                        if !echo.text.isEmpty {
                            Text(echo.text)
                                .font(.system(size: 16))
                                .foregroundStyle(AppTheme.onAccent)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(
                                    AppTheme.userBubbleFill,
                                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                                )
                                .opacity(0.72)
                        }
                        HStack(spacing: 6) {
                            if echo.fileCount > 0 {
                                Label("\(echo.fileCount) ek", systemImage: "paperclip")
                            }
                            TypingDots(color: AppTheme.textTertiary)
                            Text("Gönderiliyor…")
                        }
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                    }
                }
            }
        }
    }

    // MARK: - Alt alan (izinler, formlar, işler, besteci)

    private var bottomDock: some View {
        VStack(spacing: 8) {
            if let permission = permissions.first {
                PermissionRequestCard(
                    request: permission,
                    busy: busyPermissionID == permission.id
                ) { decision in
                    respondPermission(permission, decision: decision)
                }
                .padding(.horizontal, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if let form = forms.first {
                FormRequestCard(form: form) {
                    activeForm = form
                }
                .padding(.horizontal, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if !jobs.isEmpty {
                jobsStrip
            }
            composer
        }
        .padding(.top, 8)
        .background(AppTheme.canvas)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
        }
        .animation(.easeInOut(duration: 0.22), value: permissions.map(\.id))
        .animation(.easeInOut(duration: 0.22), value: forms.map(\.id))
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if speech.isRecording {
                listeningBar
            }
            composerBox
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var composerBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isLoadingAttachments {
                ProgressView(value: attachmentProgress)
                    .tint(AppTheme.accent)
                    .padding(.horizontal, 4)
            }
            if !attachments.isEmpty {
                attachmentPreviews
            }
            inputField
            HStack(spacing: 7) {
                plusMenu
                modelChip
                if !agents.isEmpty {
                    agentMenu
                }
                Spacer(minLength: 2)
                micButton
                sendButton
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.65), lineWidth: 0.7)
        )
        .shadow(color: AppTheme.softShadow, radius: 12, x: 0, y: 4)
    }

    private var attachmentPreviews: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(attachments) { attachment in
                    AttachmentPreview(attachment: attachment) {
                        withAnimation(.easeOut(duration: 0.15)) {
                            attachments.removeAll { $0.id == attachment.id }
                        }
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private var inputField: some View {
        ZStack(alignment: .topLeading) {
            if draft.isEmpty {
                Text("Mesaja yaz, / komut dene veya dosya ekle…")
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
                    .overlay(Circle().strokeBorder(AppTheme.border.opacity(0.6), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kaydı iptal et")

            WaveformView(tint: AppTheme.accent)
            Text("Dinleniyor…")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.textWeak)
            Spacer(minLength: 0)
            Button {
                speech.stop()
            } label: {
                Image(systemName: "stop.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.onAccent)
                    .frame(width: 30, height: 30)
                    .background(AppTheme.accentFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kaydı bitir")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(AppTheme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.6), lineWidth: 0.6))
        .shadow(color: AppTheme.softShadow, radius: 6, x: 0, y: 2)
    }

    private var modelChip: some View {
        Button {
            showModelSheet = true
            Haptics.tap()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "cpu")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Text(selectedModel?.name ?? "Model")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.textWeak)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(AppTheme.canvasWeak, in: Capsule())
            .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.45), lineWidth: 0.5))
            .frame(maxWidth: 150, alignment: .leading)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("Model seç: \(selectedModel?.name ?? "Model")")
    }

    private var agentMenu: some View {
        Menu {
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
        } label: {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 34, height: 34)
                .background(AppTheme.accentSoft, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.accent.opacity(0.25), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ajan seç: \(selectedAgent?.name ?? "Ajan")")
    }

    private var plusMenu: some View {
        Menu {
            Section("Ekle") {
                Button {
                    showPhotos = true
                } label: {
                    Label("Fotoğraf veya video", systemImage: "photo.on.rectangle")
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
                Label("Katalogu yenile", systemImage: "arrow.clockwise")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.text)
                .frame(width: 34, height: 34)
                .background(AppTheme.canvasWeak, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.border.opacity(0.45), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ekle veya komut seç")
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
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(speech.isRecording ? AppTheme.danger : AppTheme.textWeak)
                .frame(width: 34, height: 34)
                .background(speech.isRecording ? AppTheme.dangerSoft : Color.clear, in: Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(speech.isRecording ? "Mikrofonu durdur" : "Sesle yaz")
    }

    @ViewBuilder
    private var sendButton: some View {
        HStack(spacing: 6) {
            if isActive {
                Button(action: stop) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(
                            LinearGradient(
                                colors: [Color(red: 0.94, green: 0.31, blue: 0.33), Color(red: 0.82, green: 0.18, blue: 0.22)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Circle()
                        )
                        .shadow(color: Color.red.opacity(0.3), radius: 6, x: 0, y: 3)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Çalışmayı durdur")
            }
            Button(action: send) {
                ZStack {
                    if isSending {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(AppTheme.onAccent)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.onAccent)
                    }
                }
                .frame(width: 36, height: 36)
                .background(sendButtonStyle, in: Circle())
                .shadow(color: canSend ? AppTheme.accent.opacity(0.28) : Color.clear, radius: 6, x: 0, y: 3)
            }
            .disabled(!canSend || isSending)
            .buttonStyle(PressableButtonStyle())
            .animation(.easeInOut(duration: 0.15), value: canSend)
            .accessibilityLabel("Gönder")
        }
    }

    private var jobsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(jobs) { job in
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(AppTheme.accent)
                        Image(systemName: job.kind == "shell" ? "terminal" : "person.2")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.accent)
                        Text(jobLabel(job))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(AppTheme.textWeak)
                            .lineLimit(1)
                        Button {
                            cancel(job)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("İşi iptal et")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6))
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private var overflowMenu: some View {
        Menu {
            if let tokenText {
                Label(tokenText, systemImage: "number")
            }
            Divider()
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
            Button {
                showModelSheet = true
            } label: {
                Label("Model seç", systemImage: "cpu")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppTheme.text)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Diğer seçenekler")
    }

    // MARK: - Hesaplanan özellikler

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

    private var sendButtonStyle: AnyShapeStyle {
        canSend ? AnyShapeStyle(AppTheme.accentFill) : AnyShapeStyle(AppTheme.surfaceStrong)
    }

    private var activityText: String {
        guard let last = messages.last(where: { $0.type == "assistant" }),
              let part = last.content?.last else {
            return "Düşünüyor…"
        }
        if part.type == "tool" {
            let status = part.state?.status ?? ""
            if status == "running" || status == "pending" || status == "streaming" {
                return "Çalışıyor: \(part.name ?? "araç")"
            }
            return "Düşünüyor…"
        }
        if part.type == "reasoning" {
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

    // MARK: - Kaydırma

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

    // MARK: - Veri

    @MainActor
    private func poll() async {
        while !Task.isCancelled {
            await refresh()
            let nanoseconds: UInt64 = isActive ? 1_200_000_000 : 2_500_000_000
            try? await Task.sleep(nanoseconds: nanoseconds)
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
            hasLoadedOnce = true
            didReportLoadError = false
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
            if messages.isEmpty && !didReportLoadError {
                didReportLoadError = true
                errorMessage = error.localizedDescription
            }
            hasLoadedOnce = true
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
        if let client = serverStore.client {
            if let fetchedJobs = try? await client.jobs(sessionID: session.id) {
                let running = fetchedJobs.filter { $0.status == "running" }
                if running != jobs { jobs = running }
            }
            if let fetchedPermissions = try? await client.permissions(sessionID: session.id),
               fetchedPermissions != permissions {
                permissions = fetchedPermissions
            }
            if let fetchedForms = try? await client.forms(sessionID: session.id) {
                if fetchedForms != forms {
                    forms = fetchedForms
                }
                if let active = activeForm, !fetchedForms.contains(where: { $0.id == active.id }) {
                    activeForm = nil
                }
            }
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
            if let selectedModel, let updated = models.first(where: { $0.id == selectedModel.id }) {
                self.selectedModel = updated
            }
            if selectedModel == nil, let ref = session.model,
               let match = models.first(where: { $0.modelID == ref.id && $0.providerID == ref.providerID }) {
                selectedModel = match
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
        Haptics.tap()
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
        Haptics.tap()
        Task {
            do {
                try await client.switchAgent(sessionID: session.id, agent: agent.name)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func respondPermission(_ request: PermissionRequest, decision: PermissionDecision) {
        guard let client = serverStore.client else { return }
        busyPermissionID = request.id
        Task { @MainActor in
            do {
                try await client.replyPermission(
                    sessionID: session.id,
                    requestID: request.id,
                    decision: decision
                )
                permissions.removeAll { $0.id == request.id }
                Haptics.success()
                await refresh()
            } catch {
                errorMessage = error.localizedDescription
                Haptics.error()
            }
            busyPermissionID = nil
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
            text: text,
            fileCount: outgoing.count,
            sentAt: Date()
        )
        isSending = true
        Haptics.tap()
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
                draft = text
                pendingEcho = nil
                errorMessage = error.localizedDescription
                Haptics.error()
            }
        }
    }

    private func stop() {
        guard let client = serverStore.client else { return }
        Haptics.tap()
        Task {
            do {
                try await client.interrupt(sessionID: session.id)
                await refresh()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Ekler

    private func addCameraData(_ data: Data, defaultName: String, fallbackMime: String) {
        guard data.count <= 100_000_000 else {
            errorMessage = "Seçilen dosya çok büyük (en fazla 100 MB)."
            return
        }
        let mime = Self.detectMime(data, fallback: fallbackMime)
        attachments.append(
            PendingAttachment(name: defaultName, mime: mime, data: data)
        )
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        isLoadingAttachments = true
        attachmentProgress = 0
        Task {
            let total = Double(items.count)
            var done = 0.0
            var skipped = 0
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    if data.count > 100_000_000 {
                        skipped += 1
                    } else {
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
                } else {
                    skipped += 1
                }
                done += 1
                attachmentProgress = done / total
            }
            isLoadingAttachments = false
            photoItems = []
            if skipped > 0 {
                errorMessage = "\(skipped) öğe eklenemedi (boyut sınırı 100 MB veya okunamadı)."
            }
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            errorMessage = error.localizedDescription
        case .success(let urls):
            var skipped = 0
            for url in urls {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url), data.count <= 100_000_000 else {
                    skipped += 1
                    continue
                }
                let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
                attachments.append(PendingAttachment(name: url.lastPathComponent, mime: mime, data: data))
            }
            if skipped > 0 {
                errorMessage = "\(skipped) dosya eklenemedi (boyut sınırı 100 MB veya okunamadı)."
            }
        }
    }

    // MARK: - Biçimlendirme yardımcıları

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
        var lastDayKey: String?

        let calendar = Calendar.current

        func flush() {
            if let group {
                rows.append(.assistant(group))
            }
            group = nil
        }

        func dayInfo(for message: Message) -> (key: String, text: String)? {
            guard let date = message.createdDate else { return nil }
            let day = calendar.startOfDay(for: date)
            let key = "day-\(Int(day.timeIntervalSince1970))"
            let text: String
            if calendar.isDateInToday(date) {
                text = "Bugün"
            } else if calendar.isDateInYesterday(date) {
                text = "Dün"
            } else {
                text = date.formatted(.dateTime.day().month(.wide).year())
            }
            return (key, text)
        }

        for message in messages {
            if let day = dayInfo(for: message), day.key != lastDayKey {
                flush()
                rows.append(.day(id: day.key, text: day.text))
                lastDayKey = day.key
            }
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
