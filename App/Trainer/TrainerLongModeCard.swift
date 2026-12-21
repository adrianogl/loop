import Insights
import SwiftUI

struct TrainerLongModeCard: View {
    let mode: TrainerLongMode
    let suggestion: TrainerLongSuggestion?
    let onSelect: (TrainerLongMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup {
                ForEach(TrainerConstants.longModes, id: \.self) { option in
                    DSLaneCheck(title: TrainerText.longModeName(option), detail: TrainerPlanScreenText.longModeDetail(option), checked: option == mode) { onSelect(option) }
                }
            }
            if let suggestion {
                Text(TrainerText.longSuggestion(suggestion)).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            Text(TrainerText.longModeHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }
}
