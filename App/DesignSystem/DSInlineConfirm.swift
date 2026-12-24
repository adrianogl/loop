import SwiftUI

struct DSInlineConfirm: View {
    let content: DSConfirmContent
    let onKeep: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(content.title).font(.headline).foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let detail = content.subtitle ?? (content.irreversible ? DSConfirmSheetConstants.irreversible : nil) {
                    Text(detail).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            ForEach(content.groups) { group in
                DSLaneGroup(title: group.title, first: true) {
                    ForEach(group.rows) { row in DSLane(title: row.label) { DSConfirmRowValue(row: row) } }
                }
            }
            Button(content.keepTitle, action: onKeep).buttonStyle(.ds(.secondary))
            Button(content.confirmTitle, role: .destructive, action: onConfirm).buttonStyle(DSDestructiveOutlineStyle())
        }
        .padding(.top, DSSpacing.s4)
        .id(DSConfirmSheetConstants.inlineAnchor)
    }
}

struct DSInlineConfirmRevealModifier: ViewModifier {
    let isShown: Bool

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content.onChange(of: isShown) { _, shown in
                guard shown else { return }
                withAnimation(.snappy) { proxy.scrollTo(DSConfirmSheetConstants.inlineAnchor, anchor: .bottom) }
            }
        }
    }
}

extension View {
    func dsRevealsInlineConfirm(_ isShown: Bool) -> some View {
        modifier(DSInlineConfirmRevealModifier(isShown: isShown))
    }
}
