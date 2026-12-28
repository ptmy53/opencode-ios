import SwiftUI
import UIKit

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct PathCrumb {
    let title: String
    let target: String?
}

struct FileBrowserView: View {
    @EnvironmentObject private var serverStore: ServerStore
    @Environment(\.dismiss) private var dismiss

    @State private var path: String?
    @State private var entries: [DirectoryEntry] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var downloading: String?
    @State private var shareItem: ShareItem?
    @AppStorage("appearance") private var appearance = "dark"

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    if let path, !path.isEmpty {
                        breadcrumbBar(path)
                    }
                    content
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(toolbarScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .task {
                await load(nil)
            }
            .alert("Hata", isPresented: errorBinding) {
                Button("Tamam") {}
            } message: {
                Text(errorMessage ?? "")
            }
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private var toolbarScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private var navigationTitle: String {
        guard let path, !path.isEmpty else { return "Dosyalar" }
        let name = (path as NSString).lastPathComponent
        return name.isEmpty ? "Dosyalar" : name
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && entries.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                    .tint(AppTheme.accent)
                Text("Klasör yükleniyor…")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textWeak)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if entries.isEmpty {
            VStack(spacing: 12) {
                IconBadge(icon: "folder", tint: AppTheme.textWeak, size: 54)
                Text("Klasör boş")
                    .font(.headline)
                    .foregroundStyle(AppTheme.text)
                Text("Bu klasörde gösterilecek dosya yok.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textWeak)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(entries) { entry in
                        entryRow(entry)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .refreshable {
                await load(path)
            }
        }
    }

    private func entryRow(_ entry: DirectoryEntry) -> some View {
        Button {
            if entry.isDirectory {
                Haptics.tap()
                Task { await load(entry.path) }
            } else {
                Task { await download(entry) }
            }
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(entry.isDirectory ? AppTheme.accentSoft : AppTheme.canvasWeak)
                        .frame(width: 36, height: 36)
                    Image(systemName: entry.isDirectory ? "folder.fill" : fileIcon(entry.name))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(entry.isDirectory ? AppTheme.accent : AppTheme.textWeak)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(entry.isDirectory ? "Klasör" : fileKind(entry.name))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
                Spacer(minLength: 4)
                if downloading == entry.path {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(AppTheme.accent)
                } else if entry.isDirectory {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                } else {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(AppTheme.accent.opacity(0.85))
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .cardSurface(cornerRadius: 14)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(downloading != nil)
    }

    private func breadcrumbBar(_ path: String) -> some View {
        let crumbs = makeCrumbs(path)
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(crumbs.enumerated()), id: \.offset) { index, crumb in
                        if index > 0 {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        Button {
                            Haptics.tap()
                            Task { await load(crumb.target) }
                        } label: {
                            Text(crumb.title)
                                .font(.caption.weight(index == crumbs.count - 1 ? .semibold : .medium))
                                .foregroundStyle(index == crumbs.count - 1 ? AppTheme.text : AppTheme.textWeak)
                                .lineLimit(1)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    index == crumbs.count - 1 ? AppTheme.accentSoft : AppTheme.surface,
                                    in: Capsule()
                                )
                                .overlay(Capsule().strokeBorder(AppTheme.border.opacity(0.4), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                        .id(index)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .onAppear {
                if !crumbs.isEmpty {
                    proxy.scrollTo(crumbs.count - 1, anchor: .trailing)
                }
            }
        }
        .background(AppTheme.canvas.opacity(0.55))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.hairline)
                .frame(height: 0.5)
        }
    }

    private func makeCrumbs(_ path: String) -> [PathCrumb] {
        var result: [PathCrumb] = [PathCrumb(title: "Kök", target: nil)]
        if path.hasPrefix("/") {
            var current = ""
            for component in path.split(separator: "/") {
                current += "/" + component
                result.append(PathCrumb(title: String(component), target: current))
            }
        }
        if result.count == 1 {
            let name = (path as NSString).lastPathComponent
            result.append(PathCrumb(title: name.isEmpty ? path : name, target: path))
        }
        return result
    }

    private func fileIcon(_ name: String) -> String {
        switch (name as NSString).pathExtension.lowercased() {
        case "swift": return "swift"
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "svg": return "photo"
        case "pdf": return "doc.richtext"
        case "zip", "gz", "tar", "rar", "7z": return "doc.zipper"
        case "json", "md", "txt", "yml", "yaml", "xml": return "doc.text"
        case "mp4", "mov", "avi", "mkv": return "film"
        case "mp3", "wav", "m4a": return "waveform"
        default: return "doc"
        }
    }

    private func fileKind(_ name: String) -> String {
        let ext = (name as NSString).pathExtension.lowercased()
        return ext.isEmpty ? "Dosya" : "\(ext.uppercased()) dosyası"
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func parentOf(_ path: String?) -> String? {
        guard let path else { return nil }
        let parent = (path as NSString).deletingLastPathComponent
        return parent.isEmpty || parent == path ? nil : parent
    }

    private func load(_ target: String?) async {
        guard let client = serverStore.client else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let listing = try await client.listDirectory(target)
            entries = listing.data.sorted {
                if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
            path = target ?? listing.location.directory
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func download(_ entry: DirectoryEntry) async {
        guard let client = serverStore.client else { return }
        downloading = entry.path
        defer { downloading = nil }
        do {
            let data = try await client.readFile(path: entry.path)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(entry.name.isEmpty ? "dosya" : entry.name)
            try data.write(to: url, options: .atomic)
            Haptics.success()
            shareItem = ShareItem(url: url)
        } catch {
            errorMessage = error.localizedDescription
            Haptics.error()
        }
    }
}
