import SwiftUI
import UIKit

// MARK: - İzin isteği kartı

/// Sohbet ekranında, çalışma izin beklediğinde gösterilen kart.
struct PermissionRequestCard: View {
    let request: PermissionRequest
    var busy: Bool = false
    let onDecision: (PermissionDecision) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                IconBadge(icon: request.icon, tint: AppTheme.warning, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("İzin isteniyor")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.warning)
                    Text(request.actionTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.text)
                    if let message = request.message, !message.isEmpty {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textWeak)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if busy {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(AppTheme.textWeak)
                }
            }

            if let first = request.resources.first {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(AppTheme.textTertiary)
                    Text(first)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(AppTheme.textWeak)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    if request.resources.count > 1 {
                        Text("+\(request.resources.count - 1)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppTheme.codeBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 6) {
                Button("Reddet") { onDecision(.reject) }
                    .buttonStyle(DestructiveButtonStyle(fullWidth: true, compact: true))
                Button("Her Zaman") { onDecision(.always) }
                    .buttonStyle(SecondaryButtonStyle(fullWidth: true, compact: true))
                Button("İzin Ver") { onDecision(.once) }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true, compact: true))
            }
            .disabled(busy)
        }
        .padding(12)
        .background(AppTheme.warningSoft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppTheme.warning.opacity(0.35), lineWidth: 0.8)
        )
    }
}

// MARK: - Form isteği kartı

/// Sunucu kullanıcıya soru sorduğunda sohbette görünen küçük kart.
struct FormRequestCard: View {
    let form: FormInfo
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                IconBadge(icon: "checklist", tint: AppTheme.accent, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Yanıt bekleyen soru")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text(form.title.isEmpty ? "OpenCode bir soru sordu" : form.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("\(form.visibleFieldCount) alan")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textWeak)
                }
                Spacer(minLength: 0)
                Text("Yanıtla")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.onAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(AppTheme.accentFill, in: Capsule())
            }
            .padding(12)
            .background(AppTheme.accentSoft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(AppTheme.accent.opacity(0.30), lineWidth: 0.8)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}

// MARK: - Form yanıtlama sayfası

struct FormSheet: View {
    let form: FormInfo
    let onSubmit: @MainActor ([String: Any]) async throws -> Void
    let onCancel: @MainActor () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var answers: [String: FormValue] = [:]
    @State private var errors: [String: String] = [:]
    @State private var submitError: String?
    @State private var isSubmitting = false
    @State private var didLoadDefaults = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        header
                        ForEach(form.fields) { field in
                            if isVisible(field) {
                                fieldView(field)
                            }
                        }
                        if let submitError {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                Text(submitError)
                                    .font(.footnote)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(AppTheme.danger)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.dangerSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Yanıtla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(AppTheme.textWeak)
                        .disabled(isSubmitting)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .onAppear(perform: loadDefaults)
        }
        .preferredColorScheme(nil)
        .interactiveDismissDisabled(isSubmitting)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(icon: "questionmark.bubble.fill", tint: AppTheme.accent, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(form.title.isEmpty ? "OpenCode bir soru sordu" : form.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Yanıtların sunucudaki çalışmaya iletilir.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textWeak)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(cornerRadius: 18)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button("Vazgeç") {
                Task { @MainActor in
                    isSubmitting = true
                    await onCancel()
                    isSubmitting = false
                    dismiss()
                }
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: true))
            .disabled(isSubmitting)

            Button {
                submit()
            } label: {
                HStack(spacing: 6) {
                    if isSubmitting {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(AppTheme.onAccent)
                    }
                    Text("Gönder")
                }
            }
            .buttonStyle(PrimaryButtonStyle(fullWidth: true))
            .disabled(isSubmitting)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.35))
                .frame(height: 0.5)
        }
    }

    @ViewBuilder
    private func fieldView(_ field: FormField) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(field.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.text)
                if field.required == true {
                    Text("*")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.danger)
                }
            }
            if let description = field.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textWeak)
                    .fixedSize(horizontal: false, vertical: true)
            }
            switch field.type {
            case "boolean":
                boolInput(field)
            case "multiselect":
                multiInput(field)
            case "external":
                externalInput(field)
            case "number", "integer":
                numberInput(field)
            default:
                stringInput(field)
            }
            if let error = errors[field.key] {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.danger)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(cornerRadius: 18)
    }

    @ViewBuilder
    private func stringInput(_ field: FormField) -> some View {
        if let options = field.options, !options.isEmpty {
            VStack(spacing: 8) {
                ForEach(options) { option in
                    optionRow(field: field, option: option, selected: answers[field.key]?.stringValue == option.value)
                }
                if field.custom == true {
                    textInput(
                        field: field,
                        placeholder: "Diğer…",
                        text: customSingleBinding(field, options: options)
                    )
                }
            }
        } else {
            textInput(
                field: field,
                placeholder: field.placeholder ?? "Yazın…",
                text: textBinding(field),
                keyboard: keyboardType(for: field.format)
            )
        }
    }

    private func numberInput(_ field: FormField) -> some View {
        textInput(
            field: field,
            placeholder: field.placeholder ?? (field.type == "integer" ? "0" : "0.0"),
            text: numberBinding(field),
            keyboard: field.type == "integer" ? .numberPad : .decimalPad
        )
    }

    private func boolInput(_ field: FormField) -> some View {
        Toggle(isOn: Binding(
            get: { answers[field.key]?.boolValue ?? false },
            set: { setAnswer(.bool($0), field: field) }
        )) {
            Text(answers[field.key]?.boolValue == true ? "Evet" : "Hayır")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppTheme.text)
        }
        .tint(AppTheme.accent)
    }

    @ViewBuilder
    private func externalInput(_ field: FormField) -> some View {
        if let raw = field.url, let url = URL(string: raw) {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.right.square")
                    Text("Bağlantıyı aç")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    Text(url.host ?? raw)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textWeak)
                        .lineLimit(1)
                }
                .foregroundStyle(AppTheme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(AppTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private func multiInput(_ field: FormField) -> some View {
        let selected = answers[field.key]?.stringsValue ?? []
        return VStack(spacing: 8) {
            if let options = field.options {
                ForEach(options) { option in
                    optionRow(
                        field: field,
                        option: option,
                        selected: selected.contains(option.value),
                        multiple: true
                    )
                }
            }
            if field.custom == true {
                textInput(
                    field: field,
                    placeholder: "Diğer seçenekler (virgülle ayırın)…",
                    text: customMultiBinding(field)
                )
            }
        }
    }

    private func optionRow(
        field: FormField,
        option: FormOption,
        selected: Bool,
        multiple: Bool = false
    ) -> some View {
        Button {
            toggleOption(field: field, option: option, selected: selected, multiple: multiple)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: selected ? (multiple ? "checkmark.square.fill" : "largecircle.fill.circle") : (multiple ? "square" : "circle"))
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(selected ? AppTheme.accent : AppTheme.textTertiary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.displayLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.text)
                        .multilineTextAlignment(.leading)
                    if let description = option.description, !description.isEmpty {
                        Text(description)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textWeak)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? AppTheme.accentSoft : AppTheme.canvasWeak,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? AppTheme.accent.opacity(0.55) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func textInput(
        field: FormField,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(keyboard)
            .textInputAutocapitalization(field.format == "uri" || field.format == "email" ? .never : .sentences)
            .autocorrectionDisabled(field.format == "uri" || field.format == "email")
            .foregroundStyle(AppTheme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(AppTheme.canvasWeak, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        errors[field.key] != nil ? AppTheme.danger.opacity(0.7) : AppTheme.border.opacity(0.6),
                        lineWidth: 1
                    )
            )
    }

    // MARK: Bağlamalar

    private func textBinding(_ field: FormField) -> Binding<String> {
        Binding(
            get: { answers[field.key]?.stringValue ?? "" },
            set: { newValue in
                setAnswer(newValue.isEmpty ? nil : .string(newValue), field: field)
            }
        )
    }

    private func customSingleBinding(_ field: FormField, options: [FormOption]) -> Binding<String> {
        Binding(
            get: {
                let current = answers[field.key]?.stringValue ?? ""
                return options.contains(where: { $0.value == current }) ? "" : current
            },
            set: { newValue in
                setAnswer(newValue.isEmpty ? nil : .string(newValue), field: field)
            }
        )
    }

    private func numberBinding(_ field: FormField) -> Binding<String> {
        Binding(
            get: { answers[field.key]?.stringValue ?? "" },
            set: { newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty {
                    setAnswer(nil, field: field)
                } else if let number = Double(trimmed.replacingOccurrences(of: ",", with: ".")) {
                    setAnswer(.number(number), field: field)
                } else {
                    setAnswer(.string(trimmed), field: field)
                }
            }
        )
    }

    private func customMultiBinding(_ field: FormField) -> Binding<String> {
        let optionValues = Set((field.options ?? []).map(\.value))
        return Binding(
            get: {
                let current = answers[field.key]?.stringsValue ?? []
                return current.filter { !optionValues.contains($0) }.joined(separator: ", ")
            },
            set: { newValue in
                let known = (answers[field.key]?.stringsValue ?? []).filter { optionValues.contains($0) }
                let custom = newValue
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                let merged = Array(Set(known + custom)).sorted()
                setAnswer(merged.isEmpty ? nil : .strings(merged), field: field)
            }
        )
    }

    private func toggleOption(field: FormField, option: FormOption, selected: Bool, multiple: Bool) {
        if multiple {
            var current = Set(answers[field.key]?.stringsValue ?? [])
            if selected {
                current.remove(option.value)
            } else {
                current.insert(option.value)
            }
            let sorted = Array(current).sorted()
            setAnswer(sorted.isEmpty ? nil : .strings(sorted), field: field)
        } else {
            setAnswer(selected ? nil : .string(option.value), field: field)
        }
    }

    private func setAnswer(_ value: FormValue?, field: FormField) {
        if let value {
            answers[field.key] = value
        } else {
            answers.removeValue(forKey: field.key)
        }
        errors.removeValue(forKey: field.key)
        submitError = nil
    }

    // MARK: Kurallar

    private func loadDefaults() {
        guard !didLoadDefaults else { return }
        didLoadDefaults = true
        for field in form.fields {
            if let value = field.defaultValue {
                answers[field.key] = value
            } else if field.type == "boolean" {
                answers[field.key] = .bool(false)
            } else if field.type == "multiselect" {
                answers[field.key] = .strings([])
            }
        }
    }

    private func isVisible(_ field: FormField) -> Bool {
        if field.hidden == true { return false }
        guard let conditions = field.when, !conditions.isEmpty else { return true }
        for condition in conditions {
            let current = answers[condition.key]
            let equal: Bool
            switch condition.value {
            case .bool(let expected):
                equal = (current?.boolValue ?? false) == expected
            case .number(let expected):
                equal = (current?.numberValue ?? Double.nan) == expected
            case .string(let expected):
                equal = (current?.stringValue ?? "") == expected
            case .strings(let expected):
                equal = (current?.stringsValue ?? []) == expected
            }
            if condition.op == "neq" {
                if equal { return false }
            } else if !equal {
                return false
            }
        }
        return true
    }

    private func validate() -> [String: String] {
        var result: [String: String] = [:]
        for field in form.fields where isVisible(field) {
            if field.type == "boolean" || field.type == "external" { continue }
            let value = answers[field.key]
            let empty = value == nil || (value?.isEmpty ?? true)
            if empty {
                if field.required == true {
                    result[field.key] = "Bu alan zorunlu."
                }
                continue
            }
            guard let value else { continue }
            switch field.type {
            case "number", "integer":
                guard let number = value.numberValue else {
                    result[field.key] = "Geçerli bir sayı girin."
                    continue
                }
                if field.type == "integer", number.rounded() != number {
                    result[field.key] = "Tam sayı girin."
                    continue
                }
                if let minimum = field.minimum, number < minimum {
                    result[field.key] = "En az \(formatted(minimum)) olmalı."
                    continue
                }
                if let maximum = field.maximum, number > maximum {
                    result[field.key] = "En fazla \(formatted(maximum)) olmalı."
                    continue
                }
            case "string":
                let text = value.stringValue ?? ""
                if let minimum = field.minLength, text.count < minimum {
                    result[field.key] = "En az \(minimum) karakter girin."
                    continue
                }
                if let maximum = field.maxLength, text.count > maximum {
                    result[field.key] = "En fazla \(maximum) karakter girin."
                    continue
                }
                if let pattern = field.pattern, !pattern.isEmpty,
                   text.range(of: pattern, options: .regularExpression) == nil {
                    result[field.key] = "Girilen biçim geçersiz."
                    continue
                }
                if let format = field.format {
                    if format == "email", !text.contains("@") {
                        result[field.key] = "Geçerli bir e-posta adresi girin."
                        continue
                    }
                    if format == "uri", URL(string: text)?.scheme == nil {
                        result[field.key] = "Geçerli bir adres girin (ör. https://…)."
                        continue
                    }
                }
            case "multiselect":
                let items = value.stringsValue ?? []
                if let minimum = field.minItems, items.count < minimum {
                    result[field.key] = "En az \(minimum) seçenek seçin."
                    continue
                }
                if let maximum = field.maxItems, items.count > maximum {
                    result[field.key] = "En fazla \(maximum) seçenek seçin."
                    continue
                }
            default:
                break
            }
        }
        return result
    }

    private func makePayload() -> [String: Any] {
        var payload: [String: Any] = [:]
        for field in form.fields where isVisible(field) && field.type != "external" {
            guard let value = answers[field.key] else { continue }
            if value.isEmpty && field.required != true { continue }
            payload[field.key] = value.jsonValue(isInteger: field.type == "integer")
        }
        return payload
    }

    private func submit() {
        submitError = nil
        let validationErrors = validate()
        errors = validationErrors
        guard validationErrors.isEmpty else {
            submitError = "Lütfen işaretli alanları kontrol edin."
            Haptics.warning()
            return
        }
        isSubmitting = true
        let payload = makePayload()
        Task { @MainActor in
            do {
                try await onSubmit(payload)
                Haptics.success()
                isSubmitting = false
                dismiss()
            } catch {
                isSubmitting = false
                submitError = error.localizedDescription
                Haptics.error()
            }
        }
    }

    private func keyboardType(for format: String?) -> UIKeyboardType {
        switch format {
        case "email": return .emailAddress
        case "uri": return .URL
        case "date", "date-time": return .numbersAndPunctuation
        default: return .default
        }
    }

    private func formatted(_ value: Double) -> String {
        if value.rounded() == value, abs(value) < 1e15 {
            return String(Int64(value))
        }
        return String(value)
    }
}
