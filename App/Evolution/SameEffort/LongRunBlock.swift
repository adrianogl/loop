import Insights
import SwiftUI

struct LongRunBlock: View {
    let endurance: LongRunEndurance
    let isWide: Bool

    @ScaledMetric(relativeTo: .title) private var numberScale = 1.0

    private typealias C = SameEffortViewConstants
    private typealias T = SameEffortText

    var body: some View {
        NavigationLink(value: EvolutionRoute.sameEffort(.endurance)) {
            let layout = isWide
                ? AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s5 * 2))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s2))
            layout {
                facts.frame(maxWidth: .infinity, alignment: .leading)
                SameEffortChart(data: SameEffortChartBuilder.make(endurance), style: .featured).frame(maxWidth: .infinity)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, DSSpacing.s4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
        .accessibilityLabel(T.fadeSpoken(endurance))
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            HStack(alignment: .firstTextBaseline) {
                Text(C.fadeTitle).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer(minLength: 0)
                CardLinkChevron()
            }
            LongRunFigure(endurance: endurance, size: C.numberSize * numberScale)
            if let state = T.fadeState(endurance) {
                Text(state.text).font(.caption.weight(.semibold)).foregroundStyle(state.trend.map(DSDelta.textColor) ?? BrandColors.dim)
            }
            Text(T.fadeSummary(endurance)).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }
}
