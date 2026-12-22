import SwiftUI

/// Görseldeki "Any model" ekranı: koyu sayfa, üstte arama, sağda seçenekli gruplu model listesi.
struct ModelPickerSheet: View {
    let groups: [ModelGroup]
    let selected: ModelInfo?
    let onSelect: (ModelInfo) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [ModelGroup] {
        guard !query.isEmpty else { return groups }
        return groups.compactMap { group in
            let models = group.models.filter {
                $0.name.localizedCaseInsensitiveContains(query)
                    || $0.providerID.localizedCaseInsensitiveContains(query)
            }
            return models.isEmpty ? nil : ModelGroup(provider: group.provider, models: models)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(filtered) { group in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(group.provider)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textWeak)
                                    .padding(.horizontal, 16)
                                VStack(spacing: 6) {
                                    ForEach(group.models) { model in
                                        modelRow(model)
                                    }
                                }
                                .padding(.horizontal, 12)
                            }
                        }
                        if filtered.isEmpty {
                            Text("Model bulunamadı")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textTertiary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        }
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
            }
            .background(AppTheme.canvas.ignoresSafeArea())
            .navigationTitle("Modeller")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Bitti") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppTheme.textWeak)
            TextField("Model ara", text: $query)
                .textFieldStyle(.plain)
                .foregroundStyle(AppTheme.text)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.border.opacity(0.5), lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func modelRow(_ model: ModelInfo) -> some View {
        let isSelected = model.id == selected?.id
        return Button {
            onSelect(model)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.caption)
                    .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textWeak)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                        .lineLimit(1)
                    Text(model.modelID)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textWeak)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppTheme.accent)
                } else {
                    Text("Default")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? AppTheme.accent.opacity(0.55) : AppTheme.border.opacity(0.45), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }
}
