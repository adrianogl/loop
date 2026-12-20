import Insights
import SwiftUI

struct WeekScoreBars: View {
    let bars: [PlanScoreBar]

    private typealias C = WeekScoreBarsConstants

    var body: some View {
        HStack(alignment: .bottom, spacing: C.spacing) {
            ForEach(bars) { bar in
                VStack(spacing: C.markSpacing) {
                    if bars.contains(where: \.isAboveExpected) {
                        Text(C.aboveMark)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(BrandColors.ready)
                            .opacity(bar.isAboveExpected ? 1 : 0)
                    }
                    RoundedRectangle(cornerRadius: C.radius, style: .continuous)
                        .fill(bar.isShown ? BrandColors.text : BrandColors.neutralBar)
                        .frame(width: C.width, height: C.height * max(C.minimumShare, Double(bar.value) / C.fullScore))
                        .frame(height: C.height, alignment: .bottom)
                }
            }
        }
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WeeklyReportText.scoreBarsAccessibility(bars))
    }
}
