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
    private typealias T = EvolutionSummaryText

    var body: some View {
        VStack(alignment: .leading, spacing: C.blockSpacing) {
            DSAnswerHeadline(primary: T.headlinePrimary(model.verdictTitle), secondary: model.overallSentence)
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

    @ViewBuilder
    private var progress: some View {
        EvolutionForecastView(distances: model.distances(goals: goals), period: model.overallPeriod)
        HeatmapCard(columns: model.heatmapColumns, weeks: model.heatmapWeeks, fitsWidth: model.overallPeriod == .plan)
    }

    @ViewBuilder
    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                DSSectionTitle(C.indicatorsTitle)
                Text(C.comparisonTitles[model.overallPeriod] ?? "").font(.caption).foregroundStyle(BrandColors.dim).fixedSize()
            }
            .padding(.bottom, DSLaneConstants.groupLabelBottom)
            EvolutionIndicatorsGrid(indicators: model.indicators, cards: model.cardData)
            EvolutionVolumeView(volume: model.volume, plan: plan)
                .padding(.vertical, DSSpacing.s4)
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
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
