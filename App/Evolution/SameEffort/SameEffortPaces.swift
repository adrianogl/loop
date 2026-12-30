import Insights
import SwiftUI

struct SameEffortPaces: View {
    let progress: SameEffortProgress
    let beforeSize: CGFloat
    let nowSize: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            if let before = progress.before {
                Text(SameEffortText.pace(before)).font(BrandFonts.number(beforeSize)).foregroundStyle(BrandColors.dim)
                Text(SameEffortViewConstants.arrow).foregroundStyle(BrandColors.dim)
            }
            Text(SameEffortText.pace(progress.now)).font(BrandFonts.number(nowSize)).foregroundStyle(BrandColors.text)
        }
        .lineLimit(1)
        .minimumScaleFactor(EvolutionBlockConstants.minimumScale)
    }
}
