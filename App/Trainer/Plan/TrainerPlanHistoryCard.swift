import SwiftUI

struct TrainerPlanHistoryCard: View {
    @Environment(AppModel.self) private var app
    @State private var showsCycles: Bool

    init(startsExpanded: Bool = false) {
        _showsCycles = State(initialValue: startsExpanded)
    }

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        let summary = TrainerPlanSummary.history(
            versions: model.plan?.versions ?? [], weekStart: model.currentDay.weekStart,
            hasCycleAnalysis: model.cycleReview != nil, previousCycles: model.cycleSummaries.count
        )
        if model.plan != nil || summary.previousCycles > 0 {
            VStack(alignment: .leading, spacing: 0) {
                if model.plan != nil {
                    NavigationLink(value: TrainerRoute.changes) {
                        TrainerPlanRow(title: TrainerText.changesShortcut, value: summary.changes, showsChevron: true, showsDivider: false)
                    }
                    .buttonStyle(.plain)
                }
                if summary.hasCycleAnalysis {
                    NavigationLink(value: TrainerRoute.cycle) { TrainerPlanRow(title: T.cycleAnalysis, value: nil, showsChevron: true, showsDivider: model.plan != nil) }
                        .buttonStyle(.plain)
                }
                if summary.previousCycles > 0 {
                    Button { withAnimation { showsCycles.toggle() } } label: {
                        TrainerPlanRow(title: TrainerCycleText.previousTitle, showsDivider: model.plan != nil || summary.hasCycleAnalysis) {
                            Text("\(summary.previousCycles)").font(.subheadline).foregroundStyle(BrandColors.dim)
                            CardDisclosure(expanded: showsCycles)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .brandCard()
            if showsCycles {
                ForEach(model.cycleSummaries) { TrainerCycleSummaryRow(summary: $0) }
            }
        }
    }
}
