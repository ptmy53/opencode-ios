import SwiftUI

struct MessageRow: View {
    let message: Message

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
            Spacer(minLength: 40)
            Text(message.text ?? "")
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Color.accentColor.opacity(0.16),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
        }
    }

    private var assistantContent: some View {
        VStack(alignment: .leading, spacing: 8) {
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

    private func systemRow(icon: String, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
            Text(text)
                .font(.caption)
                .lineLimit(3)
        }
        .foregroundStyle(.secondary)
        .padding(.vertical, 2)
    }
}

struct MarkdownText: View {
    let text: String

    var body: some View {
        Text(attributed)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var attributed: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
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
            Text(statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Color(UIColor.tertiarySystemBackground),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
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
