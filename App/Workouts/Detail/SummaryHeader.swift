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
    var isInPlan = false
    var scoreCard: ScoreCardData?
    var showsLoad = true
    var readiness: Int?
    var width: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = SummaryHeaderConstants
    private typealias T = SummaryHeaderText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if isWide {
                HStack(alignment: .center, spacing: DSSpacing.s5) {
                    if hasOval { oval }
                    if let difficulty { TrainerDoneLoad(difficulty: difficulty).frame(width: min(C.widestLoad, max(C.narrowestLoad, width * C.loadShare))) }
                    numbers
                }
                .modifier(rule)
            } else {
                if hasOval || difficulty != nil { scoreAndLoad }
                numbers.modifier(rule)
            }
            if let scorePending {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ScoreLoadingConstants.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.attentionText)
                    note(scorePending == .weather ? ScoreLoadingConstants.weatherReason : ScoreLoadingConstants.workoutReason)
                }
            }
            if hasBreakdown, let scoreCard { ScoreBreakdown(card: scoreCard, isWide: isWide) }
            if let difficulty, let context = TrainerDifficultyText.doneContext(difficulty, weather: weather) { note(context) }
            if let context = T.context(summary, weather: weather, name: isFreeRun ? summary.title : nil, isInPlan: isInPlan) { note(context) }
            if scorePending == nil, withoutWind, score != nil { note(ScoreLoadingConstants.withoutWind) }
            if isWide { Rectangle().fill(BrandColors.line).frame(height: 1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hasBreakdown: Bool { scorePending == nil && score != nil && scoreCard?.rows.isEmpty == false }
    private var rule: SummaryHeaderRule { SummaryHeaderRule(closes: !hasBreakdown) }

    private var isWide: Bool { width >= DSTwoColumnsConstants.minimumWidth && !typeSize.isAccessibilitySize }

    private var numbers: some View {
        DSStatGrid(items: T.numbers(summary, plannedMeters: plannedMeters, showsLoad: showsLoad, readiness: readiness), columns: typeSize.isAccessibilitySize ? C.largeTextColumns : DSStatConstants.gridColumns)
    }

    private var hasOval: Bool { score != nil || scorePending != nil }

    private var scoreAndLoad: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s3)) : AnyLayout(HStackLayout(alignment: .center, spacing: DSSpacing.s5))
        return layout {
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

private struct SummaryHeaderRule: ViewModifier {
    let closes: Bool

    func body(content: Content) -> some View {
        content
            .padding(.vertical, DSSpacing.s3)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .overlay(alignment: .bottom) { if closes { Rectangle().fill(BrandColors.line).frame(height: 1) } }
    }
}
