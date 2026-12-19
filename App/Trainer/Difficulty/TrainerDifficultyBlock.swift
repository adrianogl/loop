import Insights
import SwiftUI

struct TrainerDifficultyBlock: View {
    let difficulty: TrainerWorkoutDifficulty

    var body: some View {
        let C = TrainerDifficultyConstants.self
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            TrainerDifficultyScoreLine(label: C.label, score: difficulty.plannedScore, caption: difficulty.plannedScore.map(TrainerDifficultyText.plannedCaption))
            if let score = difficulty.plannedScore {
                TrainerDifficultySegments(score: score, color: TrainerDifficultyStyle.fill(score))
            }
            if let context = TrainerDifficultyText.plannedContext(difficulty) {
                Text(context).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }
}
