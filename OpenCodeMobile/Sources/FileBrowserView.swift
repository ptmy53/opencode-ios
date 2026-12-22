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

struct FileBrowserView: View {
    @EnvironmentObject private var serverStore: ServerStore
    @Environment(\.dismiss) private var dismiss

    @State private var path: String?
    @State private var entries: [DirectoryEntry] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var downloading: String?
    @State private var shareItem: ShareItem?

    var body: some View {
        NavigationStack {
            List {
                if path != nil {
                    Button {
                        Task { await load(parentOf(path)) }
                    } label: {
                        Label("Üst klasör", systemImage: "arrow.up.left")
                            .foregroundStyle(AppTheme.text)
                    }
                }
                ForEach(entries) { entry in
                    Button {
                        if entry.isDirectory {
                            Task { await load(entry.path) }
                        } else {
                            Task { await download(entry) }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: entry.isDirectory ? "folder" : "doc")
                                .foregroundStyle(entry.isDirectory ? AppTheme.accent : AppTheme.textWeak)
                            Text(entry.name)
                                .lineLimit(1)
                                .foregroundStyle(AppTheme.text)
                            Spacer()
                            if downloading == entry.path {
                                ProgressView()
                            } else if !entry.isDirectory {
                                Image(systemName: "arrow.down.circle")
                                    .foregroundStyle(AppTheme.textWeak)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.canvas)
            .overlay {
                if isLoading {
                    ProgressView()
                } else if entries.isEmpty && errorMessage == nil {
                    Text("Klasör boş")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .navigationTitle(path.map { ($0 as NSString).lastPathComponent } ?? "Dosyalar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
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
            shareItem = ShareItem(url: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
