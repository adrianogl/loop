import Insights
import SwiftUI

struct TrainerCycleOutlookView: View {
    let outlook: [TrainerCycleOutlook]

    private typealias C = TrainerCyclePlanConstants
    private typealias T = TrainerCyclesText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            bars
            DSLaneGroup {
                ForEach(outlook) { cycle in
                    DSLane(title: TrainerCyclePlanText.cycleTitle(cycle.number), detail: T.detail(cycle)) {
                        VStack(alignment: .trailing, spacing: DSLaneConstants.detailSpacing) {
                            DSLaneValue(text: T.volume(cycle))
                            if let state = T.state(cycle) {
                                Text(state).font(.caption).foregroundStyle(T.isCurrent(cycle) ? BrandColors.accent : BrandColors.dim)
                            }
                        }
                    }
                }
            }
        }
    }

    private var bars: some View {
        let top = max(outlook.flatMap(\.weekMeters).max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: C.cycleGap) {
            ForEach(outlook) { cycle in
                VStack(spacing: DSSpacing.s1) {
                    HStack(alignment: .bottom, spacing: C.cycleBarSpacing) {
                        ForEach(Array(cycle.weekMeters.enumerated()), id: \.offset) { index, meters in
                            RoundedRectangle(cornerRadius: C.barRadius, style: .continuous)
                                .fill(color(cycle, week: index + 1))
                                .frame(maxWidth: .infinity)
                                .frame(height: C.cycleBarsHeight * meters / top)
                        }
                    }
                    .frame(height: C.cycleBarsHeight, alignment: .bottom)
                    Text(TrainerCyclePlanText.kilometers(cycle.peakMeters)).font(.caption).foregroundStyle(BrandColors.dim)
                        .lineLimit(1).minimumScaleFactor(DSStatConstants.minimumScale)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T.chartLabel(outlook))
    }

    private func color(_ cycle: TrainerCycleOutlook, week: Int) -> Color {
        switch cycle.state {
        case .done: BrandColors.text
        case .current(let current) where week == current: BrandColors.accentFill
        case .current(let current) where week < current: BrandColors.text
        default: BrandColors.text.opacity(C.forecastOpacity)
        }
    }
}
