import Insights
import SwiftUI

struct SameEffortBlock: View {
    let progress: SameEffortProgress

    @ScaledMetric(relativeTo: .title) private var numberScale = 1.0

    private typealias C = SameEffortViewConstants
    private typealias T = SameEffortText

    var body: some View {
        NavigationLink(value: EvolutionRoute.sameEffort(.pace(progress.kind))) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1) {
                    Text(C.names[progress.kind] ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(T.heartRate(progress)).font(.caption).foregroundStyle(BrandColors.dim)
                    Spacer(minLength: 0)
                    CardLinkChevron()
                }
                SameEffortPaces(progress: progress, beforeSize: C.beforeSize * numberScale, nowSize: C.numberSize * numberScale)
                if let change = T.change(progress) { DSDelta(text: change.text, trend: change.trend) }
                Text(T.summary(progress)).font(.caption).foregroundStyle(BrandColors.dim)
                Spacer(minLength: DSSpacing.s1)
                if progress.isMeasured { SameEffortChart(data: SameEffortChartBuilder.make(progress), style: .featured) }
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, DSSpacing.s4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
        .accessibilityLabel(T.spoken(progress))
    }
}
