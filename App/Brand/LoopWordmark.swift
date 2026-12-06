import SwiftUI

struct LoopWordmark: View {
    var size: CGFloat

    private typealias C = LoopWordmarkConstants

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(C.lead)
            WordmarkTrack(height: size * C.trackHeightRatio)
                .padding(.horizontal, size * C.trackSpacingRatio)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
            Text(C.trail)
        }
        .font(BrandFonts.display(size))
        .foregroundStyle(BrandColors.text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(C.name)
    }
}
