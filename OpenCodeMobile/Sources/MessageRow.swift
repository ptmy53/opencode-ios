import SwiftUI
import UIKit

struct OpenCodeMark: View {
    var size: CGFloat = 14

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .strokeBorder(AppTheme.text, lineWidth: max(1, size * 0.12))
            RoundedRectangle(cornerRadius: size * 0.07, style: .continuous)
                .fill(AppTheme.textWeak)
                .frame(width: size * 0.45, height: size * 0.45)
                .offset(y: size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Metin seçimi ve kopyalama

/// Mesaj içindeki kelimeleri uzun basarak seçmeye ve seçilen kısmı kopyalamaya yarar.
/// SwiftUI `Text(...).textSelection` LazyVStack içinde güvenilir çalışmadığı için
/// seçim doğrudan UIKit'in seçilebilir metin görünümüyle yapılır.
struct SelectableTextView: UIViewRepresentable {
    let text: String
    var fontSize: CGFloat = 16
    var isMonospaced = false
    var textColor: UIColor?
    var linkColor: UIColor?
    var onCopied: (() -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.delegate = context.coordinator
        view.adjustsFontForContentSizeCategory = true
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.accessibilityIdentifier = "selectable-message"
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        view.linkTextAttributes = [
            .foregroundColor: defaultLinkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ]
        let value = attributed()
        if let current = view.attributedText {
            if !value.isEqual(to: current) {
                view.attributedText = value
            }
        } else {
            view.attributedText = value
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? (UIScreen.main.bounds.width - 32)
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(size.height))
    }

    private var defaultLinkColor: UIColor {
        if let linkColor { return linkColor }
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0xCFDFFD) : UIColor(rgb: 0x0040DF)
        }
    }

    private var baseTextColor: UIColor {
        if let textColor { return textColor }
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0xE7E7EC) : UIColor(rgb: 0x24242A)
        }
    }

    private var inlineCodeBackground: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0x2A2A31) : UIColor(rgb: 0xECEEF4)
        }
    }

    private func scaledFontSize() -> CGFloat {
        // Dynamic Type: Ayarlar'daki yazı boyutu ayarı UIFontMetrics üzerinden uygulanır.
        let baseSize = UIFont.preferredFont(forTextStyle: .body).pointSize
        let scale = baseSize / 17.0
        return fontSize * scale
    }

    private func attributed() -> NSAttributedString {
        let size = scaledFontSize()
        let regular = isMonospaced
            ? UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
            : UIFont.systemFont(ofSize: size)
        let color = baseTextColor

        if isMonospaced {
            return NSAttributedString(
                string: text,
                attributes: [.font: regular, .foregroundColor: color]
            )
        }

        let bold = UIFont.systemFont(ofSize: size, weight: .bold)
        let italicDescriptor = regular.fontDescriptor.withSymbolicTraits(.traitItalic) ?? regular.fontDescriptor
        let italic = UIFont(descriptor: italicDescriptor, size: size)
        let code = UIFont.monospacedSystemFont(ofSize: size * 0.9, weight: .regular)
        let link = defaultLinkColor
        let result = NSMutableAttributedString()

        func append(_ string: String, _ attributes: [NSAttributedString.Key: Any]) {
            guard !string.isEmpty else { return }
            result.append(NSAttributedString(string: string, attributes: attributes))
        }

        let baseAttributes: [NSAttributedString.Key: Any] = [.font: regular, .foregroundColor: color]
        let boldAttributes: [NSAttributedString.Key: Any] = [.font: bold, .foregroundColor: color]
        let italicAttributes: [NSAttributedString.Key: Any] = [.font: italic, .foregroundColor: color]
        let codeAttributes: [NSAttributedString.Key: Any] = [
            .font: code,
            .foregroundColor: color,
            .backgroundColor: inlineCodeBackground,
        ]

        let source = text
        var index = source.startIndex
        while index < source.endIndex {
            let rest = source[index...]

            // Bağlantı: [etiket](https://...)
            if source[index] == "[",
               let closeBracket = rest.firstIndex(of: "]") {
                let afterBracket = source.index(after: closeBracket)
                if afterBracket < source.endIndex, source[afterBracket] == "(",
                   let closeParen = source[afterBracket...].firstIndex(of: ")") {
                    let label = String(source[source.index(after: index)..<closeBracket])
                    let rawURL = String(source[source.index(after: afterBracket)..<closeParen])
                    if !label.isEmpty, let url = URL(string: rawURL),
                       let scheme = url.scheme?.lowercased(),
                       ["http", "https", "mailto"].contains(scheme) {
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: regular,
                            .foregroundColor: link,
                            .link: url,
                        ]
                        append(label, attrs)
                        index = source.index(after: closeParen)
                        continue
                    }
                }
            }

            // Kalın: **metin**
            if rest.hasPrefix("**") {
                let contentStart = source.index(index, offsetBy: 2)
                if let close = source[contentStart...].range(of: "**") {
                    let content = String(source[contentStart..<close.lowerBound])
                    if !content.isEmpty {
                        append(content, boldAttributes)
                        index = close.upperBound
                        continue
                    }
                }
            }

            // Kod: `kod`
            if source[index] == "`",
               let close = source[source.index(after: index)...].firstIndex(of: "`") {
                let contentStart = source.index(after: index)
                if contentStart < close {
                    append(String(source[contentStart..<close]), codeAttributes)
                    index = source.index(after: close)
                    continue
                }
            }

            // Eğik: *metin*
            if source[index] == "*", !rest.hasPrefix("**") {
                let contentStart = source.index(after: index)
                if contentStart < source.endIndex,
                   let close = source[contentStart...].firstIndex(of: "*") {
                    let content = String(source[contentStart..<close])
                    if !content.isEmpty {
                        append(content, italicAttributes)
                        index = source.index(after: close)
                        continue
                    }
                }
            }

            append(String(source[index]), baseAttributes)
            index = source.index(after: index)
        }
        return result
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: SelectableTextView

        init(_ parent: SelectableTextView) {
            self.parent = parent
        }

        /// Uzun basınca açılan menüye "Tümünü Kopyala" ekler.
        func textView(
            _ textView: UITextView,
            editMenuForTextIn range: NSRange,
            suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            let copyAll = UIAction(title: "Tümünü Kopyala", image: UIImage(systemName: "doc.on.doc")) { [weak self] _ in
                UIPasteboard.general.string = textView.attributedText.string
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                self?.parent.onCopied?()
            }
            return UIMenu(children: suggestedActions + [copyAll])
        }
    }
}

struct SelectableText: View {
    let text: String
    var fontSize: CGFloat = 16
    var isMonospaced = false
    var textColor: UIColor?
    var linkColor: UIColor?
    var onCopied: (() -> Void)?

    var body: some View {
        SelectableTextView(
            text: text,
            fontSize: fontSize,
            isMonospaced: isMonospaced,
            textColor: textColor,
            linkColor: linkColor,
            onCopied: onCopied
        )
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Mesaj satırları

struct UserMessageRow: View {
    let message: Message

    private var timeText: String? {
        guard let date = message.createdDate else { return nil }
        return date.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        HStack(alignment: .bottom) {
            Spacer(minLength: 44)
            VStack(alignment: .trailing, spacing: 5) {
                if let files = message.files, !files.isEmpty {
                    attachedFiles(files)
                }
                if !(message.text ?? "").isEmpty {
                    SelectableText(
                        text: message.text ?? "",
                        textColor: UIColor(AppTheme.onAccent),
                        linkColor: UIColor(AppTheme.onAccent)
                    )
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        AppTheme.userBubbleFill,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6)
                    )
                    .shadow(color: AppTheme.accent.opacity(0.22), radius: 10, x: 0, y: 4)
                }
                if let timeText {
                    HStack(spacing: 4) {
                        Text(timeText)
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
    }

    @ViewBuilder
    private func attachedFiles(_ files: [Message.FileAttachment]) -> some View {
        let shown = Array(files.prefix(4))
        if shown.count == 1 {
            fileView(shown[0])
        } else {
            HStack(spacing: 6) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, file in
                    fileView(file)
                }
                if files.count > shown.count {
                    Text("+\(files.count - shown.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textWeak)
                        .frame(width: 34, height: 62)
                        .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    @ViewBuilder
    private func fileView(_ file: Message.FileAttachment) -> some View {
        if file.mime?.hasPrefix("image/") == true, let data = file.imageData {
            InlineImageThumb(data: data)
        } else if let uri = file.displayURI {
            MessageImageView(uri: uri, maxWidth: 200)
        } else {
            HStack(spacing: 6) {
                Image(systemName: file.mime?.hasPrefix("video/") == true ? "video.fill" : "doc.fill")
                    .foregroundStyle(AppTheme.accent)
                Text(file.name ?? "Dosya")
                    .lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(AppTheme.textWeak)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(AppTheme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6))
        }
    }
}

/// Kullanıcı mesajındaki küçük görsel: çözülen görsel önbellekte tutulur,
/// dokununca tam ekran görüntüleyici açılır.
struct InlineImageThumb: View {
    let data: Data

    @State private var image: UIImage?

    private var cacheKey: String {
        "inline-\(data.count)-\(data.hashValue)"
    }

    var body: some View {
        Group {
            if let image {
                Button {
                    ImageViewerCenter.shared.open(image)
                } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 62, height: 62)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.25), lineWidth: 0.6)
                        )
                }
                .buttonStyle(PressableButtonStyle())
            } else {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.canvasWeak)
                    .frame(width: 62, height: 62)
                    .overlay(ProgressView().controlSize(.mini).tint(AppTheme.textWeak))
                    .onAppear(perform: decode)
            }
        }
    }

    private func decode() {
        if let cached = ImageCache.image(for: cacheKey) {
            image = cached
            return
        }
        guard let decoded = UIImage(data: data) else { return }
        ImageCache.store(decoded, for: cacheKey)
        image = decoded
    }
}

// MARK: - Araç özeti

struct ToolSummary: Identifiable {
    let id = UUID()
    var icon: String
    var text: String
    var detail: String?
    var running: Bool
    var isError: Bool
}

private struct ReasoningBlock: View {
    let text: String
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("Düşünme süreci")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textWeak)
                    Text("\(text.count) karakter")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppTheme.textTertiary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(expanded ? "Düşünme sürecini kapat" : "Düşünme sürecini göster")

            if expanded {
                Rectangle()
                    .fill(AppTheme.hairline)
                    .frame(height: 0.5)
                SelectableText(text: text, fontSize: 13, textColor: UIColor(AppTheme.textWeak))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 10)
            }
        }
        .background(AppTheme.canvasWeak.opacity(0.75), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.45), lineWidth: 0.6)
        )
    }
}

struct AssistantMessageRow: View {
    let group: AssistantGroup

    private var hasVisibleContent: Bool {
        if group.error != nil { return true }
        return group.parts.contains { part in
            if part.type == "text" { return !(part.text ?? "").isEmpty }
            if part.type == "reasoning" { return !(part.text ?? "").isEmpty }
            if part.imageURI != nil { return true }
            if part.type == "tool" { return true }
            return false
        }
    }

    private var textParts: [String] {
        group.parts
            .filter { $0.type == "text" }
            .compactMap { $0.text }
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var reasoningText: String? {
        let values = group.parts
            .filter { $0.type == "reasoning" }
            .compactMap { $0.text }
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !values.isEmpty else { return nil }
        return values.joined(separator: "\n\n")
    }

    private var imageURIs: [String] {
        var uris: [String] = []
        for part in group.parts {
            if let uri = part.imageURI {
                uris.append(uri)
            }
            if part.type == "tool" {
                for content in part.state?.content ?? [] {
                    if content.type == "file",
                       let mime = content.mime,
                       mime.hasPrefix("image/"),
                       let uri = content.uri {
                        uris.append(uri)
                    }
                }
            }
        }
        return uris
    }

    private var toolSummaryLines: [ToolSummary] {
        var edits: [String] = []
        var shells: [String] = []
        var reads: [String] = []
        var others: [String] = []
        var failures: [String] = []
        var running = false

        for part in group.parts where part.type == "tool" {
            let name = part.name ?? "araç"
            let status = part.state?.status ?? ""
            let isRunning = status == "running" || status == "pending" || status == "streaming"
            if isRunning { running = true }
            if status == "error" {
                let message = part.state?.error?.message ?? ""
                failures.append(message.isEmpty ? name : "\(name): \(message)")
                continue
            }
            let input = part.state?.input
            let file = input?.filePath ?? input?.path
            let fileName = file.map { ($0 as NSString).lastPathComponent } ?? ""
            switch name.lowercased() {
            case "edit", "write", "patch", "multiedit", "apply_patch":
                edits.append(fileName)
            case "shell", "bash":
                shells.append(input?.command ?? input?.description ?? "")
            case "read":
                reads.append(fileName)
            default:
                others.append(name)
            }
        }

        var lines: [ToolSummary] = []
        if !edits.isEmpty {
            let unique = Array(Set(edits.filter { !$0.isEmpty })).sorted()
            if edits.count == 1, let only = unique.first {
                lines.append(ToolSummary(icon: "pencil", text: "Düzenlendi", detail: only, running: running, isError: false))
            } else {
                let detail = unique.isEmpty ? nil : unique.prefix(3).joined(separator: ", ")
                lines.append(ToolSummary(icon: "pencil", text: "\(edits.count) düzenleme", detail: detail, running: running, isError: false))
            }
        }
        if !shells.isEmpty {
            let first = shells.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let detail: String? = first.isEmpty ? nil : (first.count > 46 ? String(first.prefix(46)) + "…" : first)
            let text = shells.count == 1 ? "Komut çalıştırıldı" : "\(shells.count) komut çalıştırıldı"
            lines.append(ToolSummary(icon: "terminal", text: text, detail: detail, running: running, isError: false))
        }
        if !reads.isEmpty {
            let unique = Array(Set(reads.filter { !$0.isEmpty })).sorted()
            let detail = unique.isEmpty ? nil : unique.prefix(3).joined(separator: ", ")
            let text = reads.count == 1 ? "Dosya okundu" : "\(reads.count) dosya okundu"
            lines.append(ToolSummary(icon: "doc.text.magnifyingglass", text: text, detail: detail, running: running, isError: false))
        }
        if !others.isEmpty {
            let counts = Dictionary(grouping: others, by: { $0 }).mapValues(\.count)
            let detail = counts.keys.sorted().joined(separator: ", ")
            lines.append(ToolSummary(icon: "wrench.and.screwdriver", text: "Araç çağrıları", detail: detail, running: running, isError: false))
        }
        for failure in failures {
            let detail = failure.count > 70 ? String(failure.prefix(70)) + "…" : failure
            lines.append(ToolSummary(icon: "exclamationmark.triangle", text: "Araç başarısız", detail: detail, running: false, isError: true))
        }
        return lines
    }

    var body: some View {
        if hasVisibleContent {
            HStack(alignment: .top, spacing: 9) {
                OpenCodeMark(size: 22)
                    .padding(5)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(AppTheme.border.opacity(0.55), lineWidth: 0.6)
                    )
                    .shadow(color: AppTheme.softShadow, radius: 4, x: 0, y: 2)

                VStack(alignment: .leading, spacing: 8) {
                    if let reasoningText {
                        ReasoningBlock(text: reasoningText)
                    }
                    if !textParts.isEmpty {
                        AssistantTextBubble(parts: textParts)
                    }
                    ForEach(Array(imageURIs.enumerated()), id: \.offset) { _, uri in
                        MessageImageView(uri: uri, maxWidth: 260)
                    }
                    if let error = group.error, !error.isEmpty {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(AppTheme.danger)
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(AppTheme.danger)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.dangerSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    if !toolSummaryLines.isEmpty {
                        toolSummaryCard
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.trailing, 10)
        }
    }

    private var toolSummaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(toolSummaryLines) { line in
                HStack(alignment: .top, spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill((line.isError ? AppTheme.danger : AppTheme.accent).opacity(0.12))
                            .frame(width: 24, height: 24)
                        if line.running && !line.isError {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(AppTheme.accent)
                        } else {
                            Image(systemName: line.icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(line.isError ? AppTheme.danger : AppTheme.accent)
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(line.text)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(line.isError ? AppTheme.danger : AppTheme.text)
                        if let detail = line.detail, !detail.isEmpty {
                            Text(detail)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textWeak)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(AppTheme.canvasWeak.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.4), lineWidth: 0.6)
        )
    }
}

/// Asistan mesajının metin balonu; metin parçaları Markdown bloklarına ayrılır.
private struct AssistantTextBubble: View {
    let parts: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, text in
                MarkdownBlock(text: text)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            AppTheme.assistantBubbleFill,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.45), lineWidth: 0.6)
        )
        .shadow(color: AppTheme.softShadow, radius: 10, x: 0, y: 4)
    }
}

// MARK: - Markdown

/// Metni seçilebilir parçalara ve kod bloklarına böler.
struct MarkdownBlock: View {
    let text: String

    var body: some View {
        let segments = MarkdownText.segments(of: text)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let value):
                    let trimmed = value.trimmingCharacters(in: .newlines)
                    if !trimmed.trimmingCharacters(in: .whitespaces).isEmpty {
                        SelectableText(text: trimmed)
                    }
                case .code(let language, let value, let running):
                    CodeBlock(language: language, text: MarkdownText.cleanCode(value), isRunning: running)
                }
            }
        }
    }
}

struct CodeBlock: View {
    let language: String?
    let text: String
    var isRunning: Bool = false

    @State private var copied = false

    private var languageLabel: String {
        guard let language, !language.isEmpty else { return "KOD" }
        return language.uppercased()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                if isRunning {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(AppTheme.textWeak)
                } else {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                Text(languageLabel)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.6)
                    .foregroundStyle(AppTheme.textWeak)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    UIPasteboard.general.string = text
                    Haptics.tap()
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                        copied = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10, weight: .semibold))
                        Text(copied ? "Kopyalandı" : "Kopyala")
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(copied ? AppTheme.success : AppTheme.textWeak)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.surface.opacity(0.7), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
            ScrollView(.horizontal, showsIndicators: false) {
                SelectableText(
                    text: text,
                    fontSize: 13,
                    isMonospaced: true
                )
                .padding(11)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.codeBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6)
        )
    }
}

struct MessageImageView: View {
    let uri: String
    var maxWidth: CGFloat = 280

    @EnvironmentObject private var serverStore: ServerStore
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Button {
                    ImageViewerCenter.shared.open(image)
                } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: maxWidth)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6)
                        )
                        .shadow(color: AppTheme.softShadow, radius: 8, x: 0, y: 3)
                }
                .buttonStyle(PressableButtonStyle())
            } else if failed {
                Button {
                    failed = false
                    Task { await load() }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "photo.badge.exclamationmark")
                            .font(.title3)
                        Text("Görsel yüklenemedi · Tekrar dene")
                            .font(.caption2)
                    }
                    .foregroundStyle(AppTheme.textWeak)
                    .frame(width: min(maxWidth, 200), height: 96)
                    .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.6)
                    )
                }
                .buttonStyle(PressableButtonStyle())
            } else {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.canvasWeak)
                    .frame(width: min(maxWidth, 200), height: 120)
                    .overlay(
                        ProgressView()
                            .tint(AppTheme.textWeak)
                    )
                    .task { await load() }
            }
        }
    }

    private func load() async {
        // Önbellekte varsa yeniden indirme/çözme yapılmaz.
        if let cached = ImageCache.image(for: uri) {
            image = cached
            return
        }
        var decoded: UIImage?
        if uri.hasPrefix("data:"), let data = Self.decodeDataURI(uri) {
            decoded = UIImage(data: data)
        } else if uri.hasPrefix("media:"), let client = serverStore.client {
            let hash = String(uri.dropFirst("media:".count))
            if let data = try? await client.media(hash: hash) {
                decoded = UIImage(data: data)
            }
        } else if uri.hasPrefix("http"), let url = URL(string: uri),
                  let (data, _) = try? await URLSession.shared.data(from: url) {
            decoded = UIImage(data: data)
        }
        if let decoded {
            ImageCache.store(decoded, for: uri)
            image = decoded
        } else {
            failed = true
        }
    }

    static func decodeDataURI(_ uri: String) -> Data? {
        guard let comma = uri.firstIndex(of: ",") else { return nil }
        return Data(base64Encoded: String(uri[uri.index(after: comma)...]))
    }
}

struct NoticeRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2)
            Text(text)
                .font(.caption)
                .lineLimit(3)
        }
        .foregroundStyle(AppTheme.textWeak)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(AppTheme.canvasWeak.opacity(0.8), in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.4), lineWidth: 0.5))
        .frame(maxWidth: .infinity, alignment: .center)
        .multilineTextAlignment(.center)
    }
}

/// Sohbette gün ayracı (Bugün / Dün / tarih).
struct ChatDaySeparator: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(AppTheme.textTertiary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(AppTheme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.45), lineWidth: 0.5))
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
        }
    }
}

struct MarkdownText {
    enum Segment {
        case text(String)
        case code(language: String?, text: String, running: Bool)
    }

    /// Kod bloğu metni: fazladan boş satırları kırpar, baş/son boşlukları atar.
    static func cleanCode(_ value: String) -> String {
        var lines = value.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? "" : String(line)
        }
        while lines.first == "" { lines.removeFirst() }
        while lines.last == "" { lines.removeLast() }
        var merged: [String] = []
        for line in lines {
            if line.isEmpty, merged.last == "" { continue }
            merged.append(line)
        }
        return merged.joined(separator: "\n")
    }

    static func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
    }

    static func segments(of text: String) -> [Segment] {
        var result: [Segment] = []
        var remaining = Substring(normalized(text))
        while let fence = remaining.range(of: "```") {
            let before = String(remaining[..<fence.lowerBound])
            if !before.isEmpty { result.append(.text(before)) }
            var rest = remaining[fence.upperBound...]
            var language: String?
            if let newline = rest.firstIndex(of: "\n") {
                let rawLanguage = String(rest[..<newline]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !rawLanguage.isEmpty { language = rawLanguage }
                rest = rest[rest.index(after: newline)...]
            }
            if let end = rest.range(of: "```") {
                result.append(.code(language: language, text: String(rest[..<end.lowerBound]), running: false))
                remaining = rest[end.upperBound...]
            } else {
                // Kapanmamış kod bloğu: model hâlâ yazıyor olabilir.
                result.append(.code(language: language, text: String(rest), running: true))
                remaining = Substring("")
            }
        }
        if !remaining.isEmpty { result.append(.text(String(remaining))) }
        return result
    }
}
