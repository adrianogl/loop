import SwiftUI

struct DSExplanationText: View {
    let items: [DSExplanationItem]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: DSSpacing.s1 / 2) {
                    Text(item.title).fontWeight(.semibold).foregroundStyle(BrandColors.text)
                    Text(item.text).foregroundStyle(BrandColors.dim)
                }
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: DSExplanationConstants.maximumTextWidth, alignment: .leading)
        .padding(.vertical, DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}

struct DSExplanationButton: View {
    let subject: String
    @Binding var isOpen: Bool

    private typealias C = DSExplanationConstants

    var body: some View {
        Button { withAnimation(.snappy) { isOpen.toggle() } } label: {
            Image(systemName: C.symbol)
                .font(.subheadline)
                .foregroundStyle(isOpen ? BrandColors.accent : BrandColors.dim)
                .frame(width: C.touchSize, height: C.touchSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, (C.lineHeight - C.touchSize) / 2)
        .padding(.horizontal, (C.symbolWidth - C.touchSize) / 2)
        .accessibilityLabel(String(format: C.accessibilityFormat, subject))
        .accessibilityValue(isOpen ? DSFoldConstants.open : DSFoldConstants.closed)
    }
}

struct DSExplainedTitle: View {
    let title: String
    let items: [DSExplanationItem]
    var trailing: String?
    var style = DSExplainedTitleStyle.section
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isOpen: Bool

    init(_ title: String, items: [DSExplanationItem], trailing: String? = nil, style: DSExplainedTitleStyle = .section, isOpen: Bool = false) {
        self.title = title
        self.items = items
        self.trailing = trailing
        self.style = style
        _isOpen = State(initialValue: isOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s2) {
                Text(title)
                    .font(style == .section ? .headline : .footnote)
                    .foregroundStyle(style == .section ? BrandColors.text : BrandColors.dim)
                    .accessibilityAddTraits(.isHeader)
                if !items.isEmpty { DSExplanationButton(subject: title, isOpen: $isOpen) }
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize { trailingText.multilineTextAlignment(.trailing) }
            }
            if typeSize.isAccessibilitySize { trailingText }
            if isOpen { DSExplanationText(items: items) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var trailingText: some View {
        if let trailing { Text(trailing).font(.footnote).foregroundStyle(BrandColors.dim) }
    }
}
