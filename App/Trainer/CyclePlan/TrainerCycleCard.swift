import Insights
import LoopCore
import SwiftUI

struct TrainerCycleCard: View {
    let plan: TrainerPlan
    let cells: [TrainerWeekCell]
    let week: TrainerWeek?
    let today: Day

    private typealias T = TrainerCyclesText

    var body: some View {
        if let cycle = plan.cycle {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.cardTitle(plan, week: week)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(T.cardSubtitle(cycle)).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                TrainerPhaseProgress(cells: cells)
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

    var body: some View {
        if let record = app.trainer.renewal, let plan = app.trainer.plan, let start = plan.startMeters, let peak = plan.peakMeters {
            let tone = T.renewalTone(before: record.peakMeters, after: peak)
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.renewalTitle(record.number)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(tone.marked(T.renewalHeadline(before: record.peakMeters, after: peak)))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(tone == .neutral ? BrandColors.text : tone.color)
                    Text(record.reason).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
                DSLaneGroup {
                    DSLane(title: T.peakMeters, value: T.change(record.peakMeters, peak))
                    DSLane(title: T.startMeters, value: T.change(record.startMeters, start))
                    if app.trainer.closedCycleReview != nil {
                        NavigationLink(value: TrainerRoute.cycle) { DSLaneLink(title: T.reviewLink) }.buttonStyle(.cardLink)
                    }
                }
                TrainerKeepPeakButton()
            }
            .brandCard()
        }
    }
}
