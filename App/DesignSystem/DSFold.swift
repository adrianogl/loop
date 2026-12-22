import SwiftUI

struct DSFold<Content: View>: View {
    let title: String
    var detail: String?
    var titleFont: Font = .body.weight(.medium)
    @ViewBuilder var content: Content
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle().fill(BrandColors.line).frame(height: 1)
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack(spacing: DSSpacing.s2) {
                    Text(title).font(titleFont).foregroundStyle(BrandColors.text)
                    Spacer(minLength: DSSpacing.s2)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(BrandColors.dim) }
                    CardDisclosure(expanded: expanded)
                }
                .frame(minHeight: DSFoldConstants.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expanded ? DSFoldConstants.open : DSFoldConstants.closed)
            if expanded { content.padding(.bottom, DSSpacing.s3) }
        }
    }
}
