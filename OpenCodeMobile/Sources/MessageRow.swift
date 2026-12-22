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

struct UserMessageRow: View {
    let message: Message

    @State private var showCopied = false

    var body: some View {
        HStack {
            Spacer(minLength: 48)
            VStack(alignment: .trailing, spacing: 6) {
                if let files = message.files, !files.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(files.prefix(4).enumerated()), id: \.offset) { _, file in
                            if file.mime?.hasPrefix("image/") == true,
                               let data = file.imageData,
                               let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 56, height: 56)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            } else if let uri = file.displayURI {
                                MessageImageView(uri: uri, maxWidth: 120)
                            } else {
                                HStack(spacing: 4) {
                                    Image(systemName: "doc")
                                    Text(file.name ?? "Dosya")
                                        .lineLimit(1)
                                }
                                .font(.caption2)
                                .foregroundStyle(AppTheme.text)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(AppTheme.canvasWeak, in: Capsule())
                            }
                        }
                    }
                }
                VStack(alignment: .trailing, spacing: 4) {
                    Text(message.text ?? "")
                        .foregroundStyle(AppTheme.text)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            AppTheme.userBubble,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .onLongPressGesture(minimumDuration: 0.35) {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            UIPasteboard.general.string = message.text ?? ""
                            withAnimation(.easeOut(duration: 0.15)) { showCopied = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                                withAnimation(.easeOut(duration: 0.2)) { showCopied = false }
                            }
                        }
                    if showCopied {
                        Text("Kopyalandı")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textWeak)
                            .transition(.opacity)
                    }
                }
            }
        }
    }
}

struct ToolSummary {
    var icon: String
    var text: String
    var running: Bool
}

struct AssistantMessageRow: View {
    let group: AssistantGroup

    @State private var showCopied = false

    private var copyableText: String {
        group.parts
            .filter { $0.type == "text" }
            .compactMap { $0.text }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    private func copyAll() {
        let value = copyableText
        guard !value.isEmpty else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        UIPasteboard.general.string = value
        withAnimation(.easeOut(duration: 0.15)) { showCopied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.easeOut(duration: 0.2)) { showCopied = false }
        }
    }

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

    var body: some View {
        if hasVisibleContent {
            HStack(alignment: .top, spacing: 8) {
                OpenCodeMark(size: 14)
                    .padding(.top, 13)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(group.parts.enumerated()), id: \.offset) { _, part in
                        if part.type == "text", let text = part.text, !text.isEmpty {
                            MarkdownText(text: text)
                        } else if let uri = part.imageURI {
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
                    ForEach(Array(toolSummaryLines.enumerated()), id: \.offset) { index, line in
                        HStack(spacing: 6) {
                            if line.running && index == 0 {
                                ProgressView()
                                    .controlSize(.mini)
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
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    AppTheme.accent.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(AppTheme.accent.opacity(0.30))
                )
                .overlay(alignment: .topTrailing) {
                    if showCopied {
                        Text("Kopyalandı")
                            .font(.caption2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                            .foregroundStyle(AppTheme.text)
                            .padding(6)
                            .transition(.opacity)
                    }
                }
                .contentShape(Rectangle())
                .onLongPressGesture(minimumDuration: 0.35, perform: copyAll)
            }
            .padding(.trailing, 20)
        }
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
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: maxWidth)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else if let url = URL(string: uri), uri.hasPrefix("http") {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: maxWidth)
                    case .failure:
                        EmptyView()
                    default:
                        ProgressView()
                    }
                }
            } else if !failed {
                ProgressView()
                    .task { await load() }
            }
        }
    }

    private func load() async {
        if uri.hasPrefix("data:"), let data = Self.decodeDataURI(uri), let decoded = UIImage(data: data) {
            image = decoded
            return
        }
        if uri.hasPrefix("media:"), let client = serverStore.client {
            let hash = String(uri.dropFirst("media:".count))
            if let data = try? await client.media(hash: hash), let decoded = UIImage(data: data) {
                image = decoded
                return
            }
        }
        failed = true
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

struct MarkdownText: View {
    let text: String

    enum Segment {
        case text(String)
        case code(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Self.segments(of: text).enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let value):
                    Text(Self.attributed(value))
                        .foregroundStyle(AppTheme.bodyText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .code(let value):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(Self.cleanCode(value))
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(AppTheme.bodyText)
                            .padding(10)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(AppTheme.border.opacity(0.4))
                    )
                }
            }
        }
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

    static func attributed(_ text: String) -> AttributedString {        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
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
