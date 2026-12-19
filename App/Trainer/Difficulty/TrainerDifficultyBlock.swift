import Insights
import SwiftUI

struct TrainerDifficultyBlock: View {
    let difficulty: TrainerWorkoutDifficulty

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            TrainerIntensityLine(intensity: difficulty.plannedIntensity)
            TrainerLoadLine(score: difficulty.plannedScore)
            TrainerDifficultySegments(score: difficulty.plannedScore, color: BrandColors.text)
            Text(TrainerDifficultyText.plannedContext(difficulty)).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
        .padding(DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }
}
