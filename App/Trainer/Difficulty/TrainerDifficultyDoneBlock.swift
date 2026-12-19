import Insights
import LoopCore
import SwiftUI

struct TrainerDifficultyDoneBlock: View {
    let difficulty: TrainerWorkoutDifficulty
    let weather: RunWeather?

    var body: some View {
        let C = TrainerDifficultyConstants.self
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            TrainerDifficultyScoreLine(
                label: difficulty.hasHeartRate ? C.doneLabel : C.plannedLabel,
                score: difficulty.doneScore ?? difficulty.plannedScore,
                caption: TrainerDifficultyText.doneCaption(difficulty)
            )
            if let planned = difficulty.plannedScore {
                VStack(alignment: .leading, spacing: DSSpacing.s1 + 2) {
                    if let done = difficulty.doneScore {
                        row(C.plannedLabel, score: planned, color: TrainerDifficultyStyle.fill(planned).opacity(C.plannedOpacity), labelColor: BrandColors.dim)
                        row(C.doneLabel, score: done, color: TrainerDifficultyStyle.fill(done), labelColor: BrandColors.text)
                    } else {
                        TrainerDifficultySegments(score: planned, color: TrainerDifficultyStyle.fill(planned).opacity(C.plannedOpacity))
                    }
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
