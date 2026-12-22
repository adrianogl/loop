import Insights
import LoopCore
import SwiftUI

struct SummaryHeader: View {
    let summary: WorkoutSummary
    var weather: RunWeather?
    var score: Int?
    var scorePending: ScorePending?
    var withoutWind = false
    var activityId: Int64?
    var isFreeRun = false
    var difficulty: TrainerWorkoutDifficulty?
    var plannedMeters: Double?

    private typealias C = SummaryHeaderConstants
    private typealias T = SummaryHeaderText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if hasOval || difficulty != nil { scoreAndLoad }
            if let scorePending {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ScoreLoadingConstants.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.attentionText)
                    note(scorePending == .weather ? ScoreLoadingConstants.weatherReason : ScoreLoadingConstants.workoutReason)
                }
            }
            if let difficulty, let context = TrainerDifficultyText.doneContext(difficulty, weather: weather) { note(context) }
            DSStatGrid(items: T.numbers(summary, plannedMeters: plannedMeters)).dsRuled()
            if let context = T.context(summary, weather: weather, name: isFreeRun ? summary.title : nil, isInPlan: plannedMeters != nil) { note(context) }
            if scorePending == nil, withoutWind, score != nil { note(ScoreLoadingConstants.withoutWind) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hasOval: Bool { score != nil || scorePending != nil }

    private var scoreAndLoad: some View {
        HStack(alignment: .center, spacing: DSSpacing.s5) {
            if hasOval { oval }
            if let difficulty {
                TrainerDoneLoad(difficulty: difficulty).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.bottom, DSSpacing.s1)
    }

    @ViewBuilder
    private var oval: some View {
        if scorePending != nil {
            DSTrackOval(state: .waiting, width: C.ovalWidth, scale: .workout, accessibilityName: ScoreConstants.breakdownTitle)
        } else if let score {
            WorkoutScoreOval(score: score, activityId: activityId, width: C.ovalWidth)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }
}
