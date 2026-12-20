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
                Text(message.text ?? "")
                    .foregroundStyle(AppTheme.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        AppTheme.userBubble,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
        }
    }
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
                return (part.state?.content ?? []).contains { content in
                    content.type == "file"
                        && (content.mime ?? "").hasPrefix("image/")
                        && content.uri != nil
                }
            }
            return false
        }
    }

    var body: some View {
        if hasVisibleContent {
            HStack(alignment: .top, spacing: 8) {
                OpenCodeMark(size: 14)
                    .padding(.top, 13)

                VStack(alignment: .leading, spacing: 8) {
                    if group.notified {
                        Label("Yeni mesaj", systemImage: "bell.badge")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(AppTheme.accent)
                    }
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
                        Text(value)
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

    static func attributed(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    static func segments(of text: String) -> [Segment] {
        var result: [Segment] = []
        var remaining = Substring(text)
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
