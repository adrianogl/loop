import Insights
import LoopCore
import SwiftUI

struct TrainerDifficultyDoneBlock: View {
    let difficulty: TrainerWorkoutDifficulty
    let weather: RunWeather?

    var body: some View {
        let C = TrainerDifficultyConstants.self
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            TrainerIntensityLine(intensity: difficulty.doneIntensity ?? difficulty.plannedIntensity, note: TrainerDifficultyText.plannedIntensity(difficulty))
            TrainerLoadLine(score: difficulty.doneScore ?? difficulty.plannedScore, caption: TrainerDifficultyText.doneLoadCaption(difficulty))
            VStack(alignment: .leading, spacing: DSSpacing.s1 + 2) {
                row(C.plannedLoadLabel, score: difficulty.plannedScore, color: BrandColors.text.opacity(C.plannedOpacity), labelColor: BrandColors.dim)
                if let done = difficulty.doneScore {
                    row(C.doneLoadLabel, score: done, color: BrandColors.text, labelColor: BrandColors.text)
                }
            }
            if let context = TrainerDifficultyText.doneContext(difficulty, weather: weather) {
                Text(context).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }

    private func row(_ label: String, score: Int, color: Color, labelColor: Color) -> some View {
        HStack(spacing: DSSpacing.s2) {
            Text(label).font(.caption).foregroundStyle(labelColor).frame(width: TrainerDifficultyConstants.rowLabelWidth, alignment: .leading)
            TrainerDifficultySegments(score: score, color: color)
        }
    }
}
