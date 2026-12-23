import SwiftUI
import UIKit

struct OpenCodeMark: View {
    var size: CGFloat = 14

    var body: some View {
        ZStack {
            Rectangle()
                .strokeBorder(AppTheme.text, lineWidth: max(1, size * 0.12))
            Rectangle()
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
/// seçim doğrudan UIKit'in seçilebilir metin görünümüyle yapılır: parmağı basılı tutunca
/// kelime seçilir, sürükleyerek genişletilir; menüde "Kopyala" ve "Tümünü Kopyala" çıkar.
struct SelectableTextView: UIViewRepresentable {
    let text: String
    var fontSize: CGFloat = 16
    var isMonospaced = false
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
        let value = attributed()
        let current = view.attributedText?.string ?? "\u{0}"
        if current != value.string || view.attributedText?.length != value.length {
            view.attributedText = value
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? (UIScreen.main.bounds.width - 32)
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(size.height))
    }

    private var linkColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0xCFDFFD) : UIColor(rgb: 0x0040DF)
        }
    }

    private func attributed() -> NSAttributedString {
        // Dynamic Type: Ayarlar'daki yazı boyutu ayarı UIFontMetrics üzerinden uygulanır.
        let baseSize = UIFont.preferredFont(forTextStyle: .body).pointSize
        let scale = baseSize / 17.0
        let size = fontSize * scale
        let regular = isMonospaced
            ? UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
            : UIFont.systemFont(ofSize: size)
        let color = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0xE4E4E7) : UIColor(rgb: 0x262626)
        }

        if !isMonospaced, let attr = try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            let result = NSMutableAttributedString(attributedString: NSAttributedString(attr))
            if result.length > 0 {
                result.addAttributes([.font: regular, .foregroundColor: color], range: NSRange(location: 0, length: result.length))
                result.enumerateAttribute(.link, in: NSRange(location: 0, length: result.length)) { value, range, _ in
                    if value != nil {
                        result.addAttribute(.foregroundColor, value: linkColor, range: range)
                    }
                }
                return result
            }
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: regular,
            .foregroundColor: color,
        ]
        return NSAttributedString(string: text, attributes: attrs)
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

        /// Eski iOS davranışı için yedek: seçim yoksa uzun basmada kelime seç.
        func textViewDidChangeSelection(_ textView: UITextView) {
            guard let selected = textView.selectedTextRange, selected.isEmpty else { return }
        }
    }
}

struct SelectableText: View {
    let text: String
    var fontSize: CGFloat = 16
    var isMonospaced = false
    var onCopied: (() -> Void)?

    var body: some View {
        SelectableTextView(
            text: text,
            fontSize: fontSize,
            isMonospaced: isMonospaced,
            onCopied: onCopied
        )
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Mesaj satırları

struct UserMessageRow: View {
    let message: Message

    var body: some View {
        HStack {
            Spacer(minLength: 52)
            VStack(alignment: .trailing, spacing: 6) {
                if let files = message.files, !files.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(files.prefix(4).enumerated()), id: \.offset) { _, file in
                            if file.mime?.hasPrefix("image/") == true,
                               let data = file.imageData {
                                InlineImageThumb(data: data)
                            } else if let uri = file.displayURI {
                                MessageImageView(uri: uri, maxWidth: 120)
                            } else {
                                HStack(spacing: 4) {
                                    Image(systemName: file.mime?.hasPrefix("video/") == true ? "video" : "doc")
                                    Text(file.name ?? "Dosya")
                                        .lineLimit(1)
                                }
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textWeak)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(AppTheme.surface, in: Capsule())
                            }
                        }
                    }
                }
                if !(message.text ?? "").isEmpty {
                    SelectableText(text: message.text ?? "")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            AppTheme.userBubble,
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                }
            }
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
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.canvasWeak)
                    .frame(width: 56, height: 56)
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

struct ToolSummary {
    var icon: String
    var text: String
    var running: Bool
}

struct AssistantMessageRow: View {
    let group: AssistantGroup

    private var hasVisibleContent: Bool {
        if group.error != nil { return true }
        return group.parts.contains { part in
            if part.type == "text" {
                return !(part.text ?? "").isEmpty
            }
            if part.imageURI != nil {
                return true
            }
            if part.type == "tool" {
                return true
            }
            return false
        }
    }

    private var toolSummaryLines: [ToolSummary] {
        var edits: [String] = []
        var shells = 0
        var reads = 0
        var others: [String] = []
        var running = false

        for part in group.parts where part.type == "tool" {
            let name = part.name ?? "araç"
            let status = part.state?.status ?? ""
            if status == "running" || status == "pending" {
                running = true
            }
            let file = part.state?.input?.filePath ?? part.state?.input?.path
            switch name {
            case "edit", "write", "patch", "multiedit", "apply_patch":
                edits.append(file.map { ($0 as NSString).lastPathComponent } ?? "")
            case "shell", "bash":
                shells += 1
            case "read":
                reads += 1
            default:
                others.append(name)
            }
        }

        var lines: [ToolSummary] = []
        if !edits.isEmpty {
            let unique = Array(Set(edits.filter { !$0.isEmpty })).sorted()
            if edits.count == 1, let only = unique.first {
                lines.append(ToolSummary(icon: "pencil", text: "Düzenlendi \(only)", running: running))
            } else {
                lines.append(ToolSummary(icon: "pencil", text: "\(edits.count) düzenleme", running: running))
            }
        }
        if shells > 0 {
            lines.append(ToolSummary(
                icon: "terminal",
                text: shells == 1 ? "1 komut çalıştırıldı" : "\(shells) komut çalıştırıldı",
                running: running
            ))
        }
        if reads > 0 {
            lines.append(ToolSummary(icon: "doc.text.magnifyingglass", text: "\(reads) dosya okundu", running: running))
        }
        if !others.isEmpty {
            lines.append(ToolSummary(icon: "wrench.and.screwdriver", text: others.joined(separator: ", "), running: running))
        }
        return lines
    }

    private var textParts: [String] {
        group.parts
            .filter { $0.type == "text" }
            .compactMap { $0.text }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        if hasVisibleContent {
            VStack(alignment: .leading, spacing: 8) {
                if !textParts.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(textParts.enumerated()), id: \.offset) { _, text in
                            MarkdownBlock(text: text)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        AppTheme.assistantBubble,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(AppTheme.border.opacity(0.35), lineWidth: 0.5)
                    )
                }
                ForEach(Array(group.parts.enumerated()), id: \.offset) { _, part in
                    if let uri = part.imageURI {
                        MessageImageView(uri: uri)
                    }
                    if part.type == "tool" {
                        ForEach(Array((part.state?.content ?? []).enumerated()), id: \.offset) { _, content in
                            if content.type == "file",
                               let mime = content.mime,
                               mime.hasPrefix("image/"),
                               let uri = content.uri {
                                MessageImageView(uri: uri)
                            }
                        }
                    }
                }
                if let error = group.error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                if !toolSummaryLines.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(Array(toolSummaryLines.enumerated()), id: \.offset) { index, line in
                            HStack(spacing: 6) {
                                if line.running && index == 0 {
                                    ProgressView()
                                        .controlSize(.mini)
                                        .tint(AppTheme.textWeak)
                                } else {
                                    Image(systemName: line.icon)
                                        .font(.caption2)
                                }
                                Text(line.text)
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                            .foregroundStyle(AppTheme.textWeak)
                        }
                    }
                    .padding(.horizontal, 2)
                }
            }
            .padding(.trailing, 28)
        }
    }
}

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
                case .code(let value):
                    CodeBlock(text: MarkdownText.cleanCode(value))
                }
            }
        }
    }
}

struct CodeBlock: View {
    let text: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            SelectableText(
                text: text,
                fontSize: 13,
                isMonospaced: true
            )
            .padding(12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.5))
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
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            } else if !failed {
                ProgressView()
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
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
            Text(text)
                .font(.caption)
                .lineLimit(3)
        }
        .foregroundStyle(AppTheme.textTertiary)
        .frame(maxWidth: .infinity, alignment: .center)
        .multilineTextAlignment(.center)
        .padding(.vertical, 2)
    }
}

struct MarkdownText {
    enum Segment {
        case text(String)
        case code(String)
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
            if let newline = rest.firstIndex(of: "\n") {
                rest = rest[rest.index(after: newline)...]
            }
            if let end = rest.range(of: "```") {
                result.append(.code(String(rest[..<end.lowerBound])))
                remaining = rest[end.upperBound...]
            } else {
                result.append(.code(String(rest)))
                remaining = Substring("")
            }
        }
        if !remaining.isEmpty { result.append(.text(String(remaining))) }
        return result
    }
}
