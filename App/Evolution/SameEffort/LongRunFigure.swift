import Insights
import SwiftUI

struct LongRunFigure: View {
    let endurance: LongRunEndurance
    let size: CGFloat

    var body: some View {
        let figure = SameEffortText.fadeValue(endurance)
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(figure.value).font(BrandFonts.number(size)).foregroundStyle(BrandColors.text)
            if let unit = figure.unit { Text(unit).font(.subheadline).foregroundStyle(BrandColors.dim) }
        }
        .lineLimit(1)
        .minimumScaleFactor(EvolutionBlockConstants.minimumScale)
    }
}
