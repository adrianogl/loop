import Insights
import SwiftUI

struct TrainerPhaseProgress: View {
    let cells: [TrainerWeekCell]

    var body: some View {
        let phases = TrainerText.phaseProgress(cells)
        if !phases.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s1 + 2) {
                HStack(spacing: TrainerConstants.phaseGap) {
                    ForEach(phases) { DSProgressBar(value: $0.share, color: BrandColors.text, height: TrainerConstants.phaseBarHeight) }
                }
                HStack(spacing: TrainerConstants.phaseGap) {
                    ForEach(phases) { phase in
                        Text(phase.name)
                            .font(.caption2.weight(phase.isCurrent ? .semibold : .regular))
                            .foregroundStyle(phase.isCurrent ? BrandColors.text : BrandColors.dim)
                            .lineLimit(1)
                            .minimumScaleFactor(TrainerConstants.phaseNameScale)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}
