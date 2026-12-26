import SwiftUI

struct GeminiKeyCard: View {
    let hasKey: Bool
    let pause: GeminiPauseReason?
    @Binding var isOn: Bool
    let save: (String) async -> GeminiKeyCheck
    let remove: () -> Void
    @State private var text = ""
    @State private var isChanging = false
    @State private var isRemoving = false
    @State private var isChecking = false
    @State private var failure: String?

    private typealias T = NarrativeSettingsText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if hasKey { saved }
            if !hasKey || isChanging { entry }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .animation(.snappy, value: isChanging)
        .animation(.snappy, value: isRemoving)
    }

    @ViewBuilder
    private var saved: some View {
        Toggle(isOn: $isOn) { label(T.toggle, T.toggleDetail) }.tint(BrandColors.accentFill)
        Rectangle().fill(BrandColors.line).frame(height: 1)
        if isRemoving {
            label(T.removeTitle, T.removeDetail)
            HStack {
                Button(T.cancel) { isRemoving = false }.buttonStyle(.ds(.text))
                Spacer(minLength: DSSpacing.s2)
                Button(T.remove) {
                    isRemoving = false
                    remove()
                }
                .buttonStyle(.ds(.destructive))
            }
        } else {
            HStack(spacing: DSSpacing.s4) {
                label(T.keyTitle, T.saved)
                Spacer(minLength: 0)
                Button(isChanging ? T.cancel : T.change) { toggleChange() }.buttonStyle(.ds(.text))
                if !isChanging {
                    Button(T.remove) { isRemoving = true }.buttonStyle(.ds(.destructive)).accessibilityLabel(T.removeSpoken)
                }
            }
        }
        if let pause, let message = T.pauses[pause], isOn { note(message, color: BrandColors.attentionText) }
    }

    @ViewBuilder
    private var entry: some View {
        if !hasKey { label(T.keyTitle, T.keyDetail) }
        GeminiTextField(label: T.keyTitle, placeholder: T.keyPlaceholder, text: $text, isSecure: true)
        if let failure { note(failure, color: BrandColors.danger) }
        Button(isChecking ? T.saving : T.save) { Task { await submit() } }
            .buttonStyle(.ds(.primary))
            .disabled(isChecking || text.isEmpty)
        Link(T.studio, destination: GeminiConstants.studioURL).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
        Text(T.billing).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }

    private func label(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
            Text(title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
            Text(detail).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ text: String, color: Color) -> some View {
        Text(text).font(.footnote).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
    }

    private func toggleChange() {
        text = ""
        failure = nil
        isChanging.toggle()
    }

    private func submit() async {
        isChecking = true
        failure = nil
        let check = await save(text)
        isChecking = false
        guard check == .valid else { return failure = T.checks[check] }
        text = ""
        isChanging = false
    }
}

struct GeminiTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var keyboard = UIKeyboardType.default

    var body: some View {
        let prompt = Text(placeholder).foregroundStyle(BrandColors.dim)
        Group {
            if isSecure { SecureField(label, text: $text, prompt: prompt) } else { TextField(label, text: $text, prompt: prompt).keyboardType(keyboard) }
        }
        .font(.callout)
        .foregroundStyle(BrandColors.text)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .privacySensitive(isSecure)
        .padding(.horizontal, DSSpacing.s4)
        .frame(minHeight: DSButtonConstants.height)
        .background(BrandColors.background, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous).strokeBorder(BrandColors.cardBorder, lineWidth: 1))
    }
}
