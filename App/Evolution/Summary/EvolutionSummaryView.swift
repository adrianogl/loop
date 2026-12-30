import Insights
import SwiftUI

struct EvolutionSummaryView: View {
    let model: EvolutionModel
    let goals: [GoalSnapshot]
    let plan: TrainerPlan?
    let board: PlanBadgeBoard?
    let history: HistoryBadgeBoard?
    let challenge: PhaseChallenge?
    let opensStrength: Bool
    let onChat: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass

    private typealias C = EvolutionSummaryConstants

    var body: some View {
        VStack(alignment: .leading, spacing: C.blockSpacing) {
            DSAnswerHeadline(primary: model.headline.primary, secondary: model.headline.secondary)
            if !model.sameEffort.isEmpty {
                SameEffortSection(report: model.sameEffort, comparison: comparison)
            }
            EvolutionWhyView(model: model)
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: C.columnSpacing) {
                    VStack(alignment: .leading, spacing: C.blockSpacing) {
                        progress
                        extras
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: C.blockSpacing) {
                        details
                        chat
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                progress
                details
                extras
                chat
            }
        }
        .opacity(model.isLoadingPeriod ? C.loadingOpacity : 1)
        .animation(.default, value: model.isLoadingPeriod)
    }

    private var comparison: String { C.comparisonTitles[model.overallPeriod] ?? "" }

    @ViewBuilder
    private var progress: some View {
        let forecast = EvolutionBlocks.forecast(model.distances(goals: goals))
        if !forecast.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                DSExplainedTitle(ExplanationConstants.forecastTitle, items: ExplanationConstants.forecast, trailing: comparison)
                EvolutionBlockGrid(blocks: forecast)
            }
        }
        HeatmapCard(columns: model.heatmapColumns, weeks: model.heatmapWeeks, fitsWidth: model.overallPeriod == .plan)
    }

    @ViewBuilder
    private var details: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSExplainedTitle(C.indicatorsTitle, items: [], trailing: comparison)
            VStack(alignment: .leading, spacing: 0) {
                EvolutionBlockGrid(blocks: EvolutionBlocks.indicators(model.indicators, cards: model.cardData, sameEffort: model.sameEffort))
                EvolutionVolumeView(volume: model.volume, plan: plan)
                    .padding(.vertical, DSSpacing.s4)
                    .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: EvolutionBlockConstants.lineWidth) }
            }
        }
        EvolutionZonesView(shift: model.zoneShift, period: model.overallPeriod)
    }

    @ViewBuilder
    private var extras: some View {
        if !model.strengthWeeks.isEmpty || opensStrength {
            EvolutionStrengthSection(weeks: model.strengthWeeks, route: opensStrength ? .strength : nil)
        }
        EvolutionAchievementsSection(board: board, history: history, challenge: challenge)
    }

    private var chat: some View {
        AskIntelligenceLink(title: WorkoutChatConstants.askEvolution, action: onChat)
    }
}
