import SwiftUI

/// Modelleri sağlayıcıya göre gruplayan, aramalı seçim sayfası.
struct ModelPickerSheet: View {
    let groups: [ModelGroup]
    let selected: ModelInfo?
    let onSelect: (ModelInfo) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @AppStorage("appearance") private var appearance = "dark"

    private var filtered: [ModelGroup] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return groups }
        return groups.compactMap { group in
            let models = group.models.filter {
                $0.name.localizedCaseInsensitiveContains(trimmed)
                    || $0.providerID.localizedCaseInsensitiveContains(trimmed)
                    || $0.modelID.localizedCaseInsensitiveContains(trimmed)
            }
            return models.isEmpty ? nil : ModelGroup(provider: group.provider, models: models)
        }
    }

    private var totalCount: Int {
        filtered.reduce(0) { $0 + $1.models.count }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(spacing: 0) {
                    searchField
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            if !filtered.isEmpty {
                                Text("\(totalCount) model")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(AppTheme.textTertiary)
                                    .padding(.horizontal, 4)
                            }
                            ForEach(filtered) { group in
                                providerSection(group)
                            }
                            if filtered.isEmpty {
                                emptyState
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 32)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle("Model seç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(toolbarScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Bitti") { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                }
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

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(query.isEmpty ? AppTheme.textTertiary : AppTheme.accent)
            TextField("Model ara", text: $query)
                .textFieldStyle(.plain)
                .foregroundStyle(AppTheme.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aramayı temizle")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    query.isEmpty ? AppTheme.border.opacity(0.55) : AppTheme.accent.opacity(0.65),
                    lineWidth: query.isEmpty ? 0.7 : 1.2
                )
        )
        .shadow(color: AppTheme.softShadow, radius: 6, x: 0, y: 2)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func providerSection(_ group: ModelGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(providerInitial(group.provider))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 24, height: 24)
                    .background(AppTheme.accentSoft, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(AppTheme.accent.opacity(0.25), lineWidth: 0.5)
                    )
                Text(providerName(group.provider))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textWeak)
                Spacer(minLength: 0)
                Text("\(group.models.count)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .padding(.horizontal, 2)

            VStack(spacing: 6) {
                ForEach(group.models) { model in
                    modelRow(model)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            IconBadge(icon: "cpu", tint: AppTheme.textWeak, size: 52)
            Text("Model bulunamadı")
                .font(.headline)
                .foregroundStyle(AppTheme.text)
            Text("Farklı bir arama deneyin.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textWeak)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 44)
    }

    private func modelRow(_ model: ModelInfo) -> some View {
        let isSelected = model.id == selected?.id
        return Button {
            Haptics.tap()
            onSelect(model)
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSelected ? AppTheme.accent.opacity(0.20) : AppTheme.canvasWeak)
                        .frame(width: 34, height: 34)
                    Image(systemName: isSelected ? "sparkles" : "cpu")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textWeak)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(model.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.text)
                            .lineLimit(1)
                        if let badge = statusBadge(model.status) {
                            Text(badge.0)
                                .font(.system(size: 8, weight: .bold))
                                .textCase(.uppercase)
                                .foregroundStyle(badge.1)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(badge.1.opacity(0.14), in: Capsule())
                        }
                    }
                    Text(model.modelID)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textWeak)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 4)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textTertiary.opacity(0.7))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(
                isSelected ? AppTheme.accentSoft : AppTheme.surface,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        isSelected ? AppTheme.accent.opacity(0.55) : AppTheme.border.opacity(0.45),
                        lineWidth: isSelected ? 1.1 : 0.6
                    )
            )
            .shadow(color: AppTheme.softShadow, radius: 5, x: 0, y: 2)
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func statusBadge(_ status: String) -> (String, Color)? {
        switch status {
        case "alpha": return ("alpha", AppTheme.danger)
        case "beta": return ("beta", AppTheme.warning)
        case "deprecated": return ("eski", AppTheme.textWeak)
        default: return nil
        }
    }

    private func providerInitial(_ provider: String) -> String {
        String(provider.prefix(1)).uppercased()
    }

    private func providerName(_ provider: String) -> String {
        let known: [String: String] = [
            "openai": "OpenAI",
            "anthropic": "Anthropic",
            "google": "Google",
            "openrouter": "OpenRouter",
            "opencode": "OpenCode",
            "github-copilot": "GitHub Copilot",
            "amazon-bedrock": "Amazon Bedrock",
            "google-vertex": "Google Vertex",
            "azure": "Azure",
            "xai": "xAI",
            "mistral": "Mistral",
            "groq": "Groq",
            "deepseek": "DeepSeek",
        ]
        let key = provider.lowercased()
        if let value = known[key] { return value }
        return provider
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }
}
