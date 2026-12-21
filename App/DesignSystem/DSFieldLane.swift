import SwiftUI

struct DSFieldLane<Trailing: View>: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var secure = false
    var content: UITextContentType?
    var keyboard: UIKeyboardType = .default
    var isInvalid = false
    @ViewBuilder var trailing: Trailing

    private typealias C = DSFieldLaneConstants

    var body: some View {
        HStack(spacing: C.spacing) {
            field
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
                .textContentType(content)
                .frame(maxWidth: .infinity, minHeight: C.minHeight, alignment: .leading)
                .accessibilityLabel(label)
            trailing
        }
        .padding(.horizontal, C.horizontalPadding)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(isInvalid ? BrandColors.danger : BrandColors.line)
                .frame(height: isInvalid ? C.invalidLine : C.line)
        }
    }

    @ViewBuilder
    private var field: some View {
        let prompt = Text(placeholder).foregroundStyle(BrandColors.dim)
        if secure {
            SecureField(label, text: $text, prompt: prompt)
        } else {
            TextField(label, text: $text, prompt: prompt)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .emailAddress || keyboard == .URL ? .never : .words)
                .autocorrectionDisabled()
        }
    }
}

extension DSFieldLane where Trailing == DSFieldLaneLabel {
    init(label: String, placeholder: String, text: Binding<String>, secure: Bool = false, content: UITextContentType? = nil, keyboard: UIKeyboardType = .default, isInvalid: Bool = false) {
        self.init(label: label, placeholder: placeholder, text: text, secure: secure, content: content, keyboard: keyboard, isInvalid: isInvalid) {
            DSFieldLaneLabel(text: label)
        }
    }
}

extension DSFieldLane where Trailing == EmptyView {
    init(placeholder: String, text: Binding<String>, secure: Bool = false, content: UITextContentType? = nil, keyboard: UIKeyboardType = .default, isInvalid: Bool = false) {
        self.init(label: placeholder, placeholder: placeholder, text: text, secure: secure, content: content, keyboard: keyboard, isInvalid: isInvalid) {
            EmptyView()
        }
    }
}

struct DSFieldLaneLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(BrandColors.dim)
            .accessibilityHidden(true)
    }
}
