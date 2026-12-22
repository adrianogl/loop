import SwiftUI

struct DSTextLink: View {
    let title: String
    var color = BrandColors.accent

    var body: some View {
        HStack(spacing: DSSpacing.s1) {
            Text(title).font(.body)
            Spacer(minLength: DSSpacing.s2)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, minHeight: DSFoldConstants.rowHeight, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isLink)
    }
}
