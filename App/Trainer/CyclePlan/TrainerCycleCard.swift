import Insights
import LoopCore
import SwiftUI

struct TrainerCycleCard: View {
    let plan: TrainerPlan
    let cells: [TrainerWeekCell]
    let week: TrainerWeek?
    let today: Day
    var race: TrainerRaceOption?
    var onRaceAction: (RaceCycleAction) -> Void = { _ in }

    private typealias T = TrainerCyclesText

    var body: some View {
        if let cycle = plan.cycle {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.cardTitle(plan, week: week)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(T.cardSubtitle(cycle)).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                TrainerPhaseProgress(cells: cells)
                if let race { TrainerCycleRaceSection(plan: plan, race: race, today: today, onAction: onRaceAction) }
                if cycle.continuous {
                    NavigationLink(value: TrainerRoute.cycles) {
                        DSLane(title: T.title, detail: T.peaksLine(TrainerEngine.cycleOutlook(plan, today: today)), showsChevron: true)
                    }
                    .buttonStyle(.cardLink)
                }
            }
            .brandCard()
        }
    }
}

struct TrainerRenewalSection: View {
    @Environment(AppModel.self) private var app

    private typealias T = TrainerCyclesText
    private typealias E = TrainerEmphasisText
    private typealias S = TrainerCyclePartialText

    var body: some View {
        if let record = app.trainer.renewal, let plan = app.trainer.plan, let start = plan.startMeters, let peak = plan.peakMeters {
            let choice = TrainerEngine.currentRenewalChoice(plan)
            let hasFewerRuns = choice?.option == .fewerRuns
            let reviewed = choice?.peakMeters ?? peak
            let tone = T.renewalTone(before: record.peakMeters, after: reviewed)
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.renewalTitle(record.number)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(tone.marked(hasFewerRuns ? TrainerRenewalChoiceText.fewerRunsHeadline(plan) : T.renewalHeadline(before: record.peakMeters, after: reviewed)))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(tone == .neutral ? BrandColors.text : tone.color)
                    if !hasFewerRuns {
                        Text(record.reason).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                }
                DSLaneGroup {
                    if let missed = record.missedRuns {
                        DSLane(title: TrainerRenewalChoiceText.runsDone, value: TrainerRenewalChoiceText.runs(missed))
                    }
                    DSLane(title: T.peakMeters, value: T.change(record.peakMeters, peak))
                    DSLane(title: T.startMeters, value: T.change(record.startMeters, start))
                    if plan.cycle?.focus == .performance {
                        DSLane(title: E.title, detail: E.cause(plan), value: E.change(from: record.emphasis, to: TrainerEngine.currentEmphasis(plan)), style: .text)
                    }
                    if app.trainer.closedCycleReview != nil {
                        NavigationLink(value: TrainerRoute.cycle) { DSLaneLink(title: T.reviewLink) }.buttonStyle(.cardLink)
                    }
                }
                TrainerKeepPeakButton()
                TrainerRenewalChoiceView(plan: plan, record: record)
                if let suggestion = app.trainer.renewalSuggestion, let first = plan.firstDay {
                    nextStep(plan, suggestion: suggestion, week: first)
                }
            }
            .brandCard()
        }
    }

    private func nextStep(_ plan: TrainerPlan, suggestion: TrainerCycleSuggestion, week: Day) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(S.nextStep(suggestion)).font(.headline).foregroundStyle(BrandColors.text)
            Text(S.nextStepReason(suggestion)).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            TrainerCycleDecisionButtons(week: week, suggestion: suggestion, accept: S.changeFocus, keep: S.stay(suggestion))
            Text(S.renewalStart(TrainerEngine.renewalChoiceStart(plan, history: app.trainer.cycleHistory, today: app.trainer.currentDay), first: week))
                .font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, DSSpacing.s3)
    }
}
