import Insights
import SwiftUI
import WorkoutAnalysis

struct PlannedRunPage: View {
    let data: PlannedRunPageData
    let briefing: PlannedBriefing
    var gel: GelPlan?
    var showsChat = false
    let width: CGFloat
    var onAsk: () -> Void = {}

    private typealias C = PlannedViewConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSAnswerHeadline(primary: data.title, secondary: data.summary)
                Text(data.origin).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            numbers
            if !data.stages.isEmpty, !hasSingleStage { TrainerShapeChart(bars: data.bars, height: isWide ? TrainerStageConstants.wideChartHeight : TrainerStageConstants.chartHeight) }
            if isWide {
                DSTwoColumns {
                    column {
                        stages
                        PlannedExpectedSection(expected: briefing.expected)
                        PlannedAttentionSection(items: briefing.attention)
                        PlannedPlanBSection(items: briefing.planB)
                        gelSection
                    }
                } trailing: {
                    column {
                        comparison
                        TrainerWorkoutReason(reason: data.reason, method: data.method)
                        closing
                    }
                }
            } else {
                column {
                    stages
                    PlannedExpectedSection(expected: briefing.expected)
                    comparison
                    TrainerWorkoutReason(reason: data.reason, method: data.method)
                    PlannedAttentionSection(items: briefing.attention)
                    PlannedPlanBSection(items: briefing.planB)
                    gelSection
                    closing
                }
            }
        }
    }

    private var isWide: Bool { width >= DSTwoColumnsConstants.minimumWidth }
    private var hasSingleStage: Bool { data.stages.count == 1 && data.bars.count <= 1 }

    private func column<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: C.sectionSpacing) { content() }
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var numbers: some View {
        if data.difficulty != nil || !data.numbers.isEmpty {
            TrainerDayNumbers(difficulty: data.difficulty, items: data.numbers, isWide: isWide)
        }
    }

    @ViewBuilder
    private var stages: some View {
        if !data.stages.isEmpty || briefing.progression != nil {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                TrainerStageList(rows: data.stages, hidesFirstLine: isWide || hasSingleStage)
                if let note = data.stridesNote { PlannedFootnote(text: note) }
                if let progression = briefing.progression { PlannedFootnote(text: progression) }
            }
        }
    }

    @ViewBuilder
    private var comparison: some View {
        if !briefing.comparison.isEmpty { PlanComparisonCard(rows: briefing.comparison, note: briefing.comparisonNote) }
    }

    @ViewBuilder
    private var gelSection: some View {
        if let gel { PlannedTitledSection(title: GelPlanText.sectionTitle(gel)) { GelSection(plan: gel) } }
    }

    @ViewBuilder
    private var closing: some View {
        PlannedPreviousSection(briefing: briefing)
        PlannedCarrySection(items: briefing.carry)
        PlannedRaceNoteSection(note: briefing.raceNote)
        if showsChat { AskIntelligenceLink(title: C.ask, isPrimary: true, action: onAsk) }
    }
}
