import SwiftUI

struct DSConfirmSheet: View {
    let content: DSConfirmContent
    var onSave: () -> Void = {}
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView {
            DSConfirmSheetBody(content: content, onKeep: { dismiss() }, onSave: {
                onSave()
                dismiss()
            }, onConfirm: {
                onConfirm()
                dismiss()
            })
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .dsModalDetents(height > 0 ? [.height(height)] : [.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(BrandColors.background)
    }
}

struct DSConfirmSheetBody: View {
    let content: DSConfirmContent
    let onKeep: () -> Void
    var onSave: () -> Void = {}
    let onConfirm: () -> Void

    private typealias C = DSConfirmSheetConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ForEach(Array(content.groups.enumerated()), id: \.element.id) { index, group in
                DSLaneGroup(title: group.title, first: index == 0) {
                    ForEach(group.rows) { row in
                        DSLane(title: row.label) { DSConfirmRowValue(row: row) }
                    }
                }
                .padding(.top, index == 0 ? DSSpacing.s3 : 0)
            }
            actions.padding(.top, DSSpacing.s5)
        }
        .padding(.horizontal, DSSpacing.s5)
        .padding(.top, C.topPadding)
        .padding(.bottom, C.bottomPadding)
        .frame(maxWidth: C.maxWidth)
        .frame(maxWidth: .infinity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(content.title)
                .font(.system(size: C.titleSize, weight: .bold))
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle = content.subtitle {
                Text(subtitle).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if content.irreversible {
                DSStatusLine(tone: .bad, text: C.irreversible)
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch content.style {
        case .destructive:
            VStack(spacing: 0) {
                if let saveTitle = content.saveTitle {
                    Button(saveTitle, action: onSave).buttonStyle(.ds(.primary)).padding(.bottom, DSSpacing.s2)
                }
                Button(content.keepTitle, action: onKeep).buttonStyle(.ds(.secondary))
                Spacer().frame(height: C.destructiveGap)
                Button(content.confirmTitle, role: .destructive, action: onConfirm).buttonStyle(DSDestructiveOutlineStyle())
            }
        case .neutral, .primary:
            VStack(spacing: DSSpacing.s1) {
                Button(content.confirmTitle, action: onConfirm).buttonStyle(.ds(content.style == .primary ? .primary : .secondary))
                Button(content.keepTitle, action: onKeep)
                    .buttonStyle(.ds(.text))
                    .frame(maxWidth: .infinity, minHeight: C.minTap)
                    .contentShape(Rectangle())
            }
        }
    }
}

struct DSConfirmRowValue: View {
    let row: DSConfirmRow

    var body: some View {
        switch row.tone {
        case .plain:
            Text(row.value).font(.footnote).foregroundStyle(BrandColors.dim).multilineTextAlignment(.trailing)
        case .attention:
            Text(DSStateTone.attention.mark + DSStateBadgeConstants.separator + row.value)
                .font(.footnote)
                .foregroundStyle(BrandColors.attentionText)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct DSDestructiveOutlineStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BrandColors.danger)
            .frame(maxWidth: .infinity, minHeight: DSButtonConstants.height)
            .background(shape.strokeBorder(BrandColors.danger, lineWidth: DSConfirmSheetConstants.outlineWidth))
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? DSButtonConstants.pressedOpacity : 1) : DSButtonConstants.disabledOpacity)
    }
}

struct DSConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let content: DSConfirmContent
    let onSave: () -> Void
    let onConfirm: () -> Void
    @State private var choice: DSConfirmChoice?

    func body(content view: Content) -> some View {
        view.dsModal(isPresented: $isPresented, onDismiss: runChoice) {
            DSConfirmSheet(content: content, onSave: { choice = .save }) { choice = .confirm }
        }
    }

    private func runChoice() {
        let chosen = choice
        choice = nil
        switch chosen {
        case .save: onSave()
        case .confirm: onConfirm()
        case nil: break
        }
    }
}

struct DSItemConfirmationModifier<Item>: ViewModifier {
    @Binding var item: Item?
    let content: DSConfirmContent
    let onConfirm: (Item) -> Void
    @State private var pending = DSPendingConfirmation<Item>()

    func body(content view: Content) -> some View {
        view.dsModal(isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } }), onDismiss: { pending.run(onConfirm) }) {
            DSConfirmSheet(content: content) { pending.confirm(item) }
        }
    }
}

extension View {
    func dsConfirmation(isPresented: Binding<Bool>, content: DSConfirmContent, onSave: @escaping () -> Void = {}, onConfirm: @escaping () -> Void) -> some View {
        modifier(DSConfirmationModifier(isPresented: isPresented, content: content, onSave: onSave, onConfirm: onConfirm))
    }

    func dsConfirmation<Item>(item: Binding<Item?>, content: DSConfirmContent, onConfirm: @escaping (Item) -> Void) -> some View {
        modifier(DSItemConfirmationModifier(item: item, content: content, onConfirm: onConfirm))
    }
}
