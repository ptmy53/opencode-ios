import SwiftUI

struct ChatView: View {
    let session: SessionSummary

    @EnvironmentObject private var serverStore: ServerStore

    @State private var messages: [Message] = []
    @State private var draft = ""
    @State private var isActive = false
    @State private var isSending = false
    @State private var errorMessage: String?

    var body: some View {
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
                    ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                        MessageRow(
                            message: message,
                            showsMark: message.type != "assistant"
                                || index == 0
                                || messages[index - 1].type != "assistant"
                        )
                        .id(message.id)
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
            .safeAreaInset(edge: .bottom) {
                composer
            }
        }
        .navigationTitle(session.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await poll() }
        .alert("Hata", isPresented: errorBinding) {
            Button("Tamam") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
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
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AppTheme.canvas)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let client = serverStore.client else { return }
        draft = ""
        isSending = true
        Task {
            defer { isSending = false }
            do {
                try await client.sendPrompt(
                    sessionID: session.id,
                    text: text,
                    messageID: ServerID.messageID()
                )
                isActive = true
                await refresh()
            } catch {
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
}
