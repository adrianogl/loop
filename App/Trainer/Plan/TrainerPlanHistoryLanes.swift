import SwiftUI

struct TrainerPlanHistoryLanes: View {
    @Environment(AppModel.self) private var app

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        let summary = TrainerPlanSummary.history(
            versions: model.plan?.versions ?? [], weekStart: model.currentDay.weekStart,
            hasCycleAnalysis: model.cycleReview != nil, previousCycles: model.cycleSummaries.count
        )
        if model.plan != nil || summary.hasCycleAnalysis {
            DSLaneGroup(title: currentTitle, first: true) {
                if model.plan != nil, !model.cycleEnded {
                    NavigationLink(value: TrainerRoute.goal) { DSLane(title: PlanTopBarConstants.goal, showsChevron: true) }
                        .buttonStyle(.plain)
                }
                if let plan = model.plan {
                    NavigationLink(value: TrainerRoute.changes) {
                        DSLane(
                            title: TrainerPlanPageText.changesLane, detail: summary.changes,
                            value: plan.versions.last.map(TrainerPlanPageText.version) ?? T.noChanges, color: BrandColors.dim, style: .text, showsChevron: true
                        )
                    }
                    .buttonStyle(.plain)
                }
                if summary.hasCycleAnalysis {
                    NavigationLink(value: TrainerRoute.cycle) { DSLane(title: model.cycleEnded ? PlanTopBarConstants.cycle : PlanTopBarConstants.previousCycle, showsChevron: true) }
                        .buttonStyle(.plain)
                }
            }
        }
        if summary.previousCycles > 0 {
            DSLaneGroup(title: TrainerCycleText.previousTitle) {
                ForEach(model.cycleSummaries) { TrainerCycleSummaryRow(summary: $0) }
            }
        }
    }

    private var currentTitle: String {
        let progress = model.plan.flatMap { TrainerText.weekProgress(index: model.visibleWeek?.number, total: $0.weekCount) }
        return [T.currentCycle, progress].compactMap { $0 }.joined(separator: MoreText.separator)
    }
}
