import SwiftUI

struct DSSectionHeader: View {
    let title: String
    var trailing: String?
    var trailingColor: Color = BrandColors.dim
    var showsChevron = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            DSSectionTitle(title)
            DSSectionTrailing(text: trailing, color: trailingColor, showsChevron: showsChevron)
        }
    }
}

struct DSSectionTrailing: View {
    let text: String?
    var color: Color = BrandColors.dim
    var showsChevron = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1) {
            if let text {
                Text(text).font(.footnote).foregroundStyle(color).monospacedDigit().multilineTextAlignment(.trailing)
            }
            if showsChevron { CardLinkChevron() }
        }
        .layoutPriority(1)
    }
}
