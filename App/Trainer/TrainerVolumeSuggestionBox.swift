import Insights
import SwiftUI

struct TrainerVolumeSuggestionBox: View {
    let suggestion: TrainerVolumeSuggestion
    let inUse: Bool
    let use: () -> Void

    var body: some View {
        Button(action: use) {
            DSLane(
                title: TrainerText.volumeSuggestionTitle(start: suggestion.startMeters, peak: suggestion.peakMeters),
                detail: TrainerText.volumeSuggestionReason(suggestion)
            ) {
                Text(inUse ? TrainerText.volumeSuggestionInUse : TrainerText.volumeSuggestionUse)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(inUse ? BrandColors.text : BrandColors.accent)
            }
        }
        .buttonStyle(.cardLink)
        .disabled(inUse)
    }
}
