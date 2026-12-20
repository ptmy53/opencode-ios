import SwiftUI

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

struct MessageRow: View {
    let message: Message
    var showsMark = true

    var body: some View {
        switch message.type {
        case "user":
            userBubble
        case "assistant":
            assistantContent
        case "shell":
            systemRow(icon: "terminal", text: message.command ?? "Kabuk komutu")
        case "compaction":
            systemRow(icon: "rectangle.compress.vertical", text: message.summary ?? "Bağlam sıkıştırıldı")
        case "synthetic":
            if let description = message.description {
                systemRow(icon: "info.circle", text: description)
            }
        case "idle":
            if message.outcome == "failed" {
                systemRow(icon: "exclamationmark.triangle", text: message.error?.message ?? "Çalışma başarısız oldu")
            }
        default:
            EmptyView()
        }
    }

    private var userBubble: some View {
        HStack {
            Spacer(minLength: 48)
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

    private var assistantContent: some View {
        HStack(alignment: .top, spacing: 10) {
            Group {
                if showsMark {
                    OpenCodeMark(size: 14)
                } else {
                    Color.clear
                }
            }
            .frame(width: 14, height: 14)
            .padding(.top, 3)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array((message.content ?? []).enumerated()), id: \.offset) { _, part in
                    if part.type == "text", let text = part.text, !text.isEmpty {
                        MarkdownText(text: text)
                    } else if part.type == "tool" {
                        ToolRow(part: part)
                    }
                }
                if let error = message.error?.message {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func systemRow(icon: String, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
            Text(text)
                .font(.caption)
                .lineLimit(4)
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

struct ToolRow: View {
    let part: Message.ContentPart

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(color)
            Text(part.name ?? "araç")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.text)
            Text(statusText)
                .font(.caption2)
                .foregroundStyle(AppTheme.textWeak)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            AppTheme.canvasWeak,
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.35))
        )
    }

    private var status: String { part.state?.status ?? "" }

    private var icon: String {
        switch status {
        case "completed": return "checkmark.circle"
        case "error": return "xmark.octagon"
        default: return "wrench.and.screwdriver"
        }
    }

    private var color: Color {
        switch status {
        case "completed": return .green
        case "error": return .red
        default: return .orange
        }
    }

    private var statusText: String {
        switch status {
        case "completed": return "tamamlandı"
        case "error": return "hata"
        case "running": return "çalışıyor"
        case "pending": return "bekliyor"
        default: return status
        }
    }
}
