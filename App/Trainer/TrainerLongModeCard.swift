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
                    Button { onSelect(option) } label: {
                        DSLane(title: TrainerText.longModeName(option), detail: TrainerPlanScreenText.longModeDetail(option)) {
                            if option == mode {
                                Text(TrainerPlanScreenText.selectedMark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                            }
                        }
                    }
                    .buttonStyle(.cardLink)
                    .accessibilityAddTraits(option == mode ? .isSelected : [])
                }
            }
            if let suggestion {
                Text(TrainerText.longSuggestion(suggestion)).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            Text(TrainerText.longModeHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }
}
