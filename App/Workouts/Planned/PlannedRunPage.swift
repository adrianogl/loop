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
            if !data.stages.isEmpty { TrainerShapeChart(bars: data.bars, height: isWide ? TrainerStageConstants.wideChartHeight : TrainerStageConstants.chartHeight) }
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

    private func column<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: C.sectionSpacing) { content() }
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var numbers: some View {
        if isWide, let difficulty = data.difficulty {
            TrainerDayNumbers(difficulty: difficulty, items: data.numbers + contextItems, width: width)
        } else {
            if let difficulty = data.difficulty { TrainerPlannedLoad(difficulty: difficulty) }
            VStack(spacing: 0) {
                if !data.numbers.isEmpty { DSNumberRow(items: data.numbers) }
                if !contextItems.isEmpty { DSNumberRow(items: contextItems, hasTopRule: data.numbers.isEmpty, fillsWidth: false) }
            }
        }
    }

    @ViewBuilder
    private var stages: some View {
        if !data.stages.isEmpty || briefing.progression != nil {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                TrainerStageList(rows: data.stages, hidesFirstLine: isWide)
                if let note = data.stridesNote { PlannedFootnote(text: note) }
                if let progression = briefing.progression { PlannedFootnote(text: progression) }
            }
        }
    }

    @ViewBuilder
    private var comparison: some View {
        if !briefing.comparison.isEmpty { PlanComparisonCard(rows: briefing.comparison, note: briefing.comparisonNote) }
    }

    private var contextItems: [DSStatItem] { briefing.contextItems }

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
