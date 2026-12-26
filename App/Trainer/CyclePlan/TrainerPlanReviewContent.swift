import Insights
import LoopCore
import SwiftUI

struct TrainerPlanReviewContent: View {
    let plan: TrainerPlan
    let today: Day

    private typealias T = TrainerPlanReviewText
    private typealias P = TrainerCyclePlanText
    private typealias B = TrainerPlanReviewBuilder

    var body: some View {
        let phases = B.phases(plan)
        VStack(alignment: .leading, spacing: DSSpacing.s6) {
            header
            volume
            phaseSummary(phases)
            if let cycle = plan.cycle { expectation(cycle) }
            if plan.cycle?.focus == .performance {
                let emphasis = TrainerEngine.currentEmphasis(plan)
                section(T.emphasisTitle(emphasis), T.emphasisText(emphasis, runs: plan.structure.values.filter { $0 != .off && $0 != .race }.count))
            }
            ForEach(phases) { phase in
                DSLaneGroup(title: phase.name, first: true) {
                    ForEach(phase.weeks) { TrainerReviewWeekLane(week: $0) }
                }
            }
            lanes(T.firstWeekTitle, B.firstWeek(plan))
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                lanes(T.pacesTitle, B.paces(plan))
                caption(T.pacesCaption)
            }
            if let cycle = plan.cycle, let last = plan.lastDay {
                reviews(cycle, last: last)
                section(T.endTitle, T.ending(cycle, after: last))
                if cycle.continuous {
                    VStack(alignment: .leading, spacing: DSSpacing.s3) {
                        DSSectionTitle(T.nextTitle)
                        TrainerCycleOutlookView(outlook: TrainerEngine.cycleOutlook(plan, today: today))
                        caption(T.nextCaption)
                    }
                }
            }
            section(T.changesTitle, T.changesText)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(T.title(plan)).font(.title3.weight(.semibold)).foregroundStyle(BrandColors.text).accessibilityAddTraits(.isHeader)
            Text(T.subtitle(plan)).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            if let fit = plan.cycle.flatMap({ P.fit($0.focus, weeks: $0.weeks) }) {
                Text(fit.summary).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
            DSStatGrid(items: B.stats(plan), columns: TrainerCyclePlanConstants.statColumns).padding(.top, DSSpacing.s3)
        }
    }

    @ViewBuilder
    private var volume: some View {
        let weeks = plan.ownWeeks.sorted { $0.index < $1.index }
        if let first = weeks.first, let last = weeks.last {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                DSSectionTitle(T.volumeTitle)
                TrainerWeekVolumeBars(
                    values: weeks.map(\.plannedMeters), light: Set(weeks.indices.filter { weeks[$0].isRecovery }),
                    leading: T.axis(week: first.index, meters: first.plannedMeters), trailing: T.axis(week: last.index, meters: last.plannedMeters),
                    label: T.volumeTitle
                )
                caption(T.volumeCaption)
            }
        }
    }

    private func phaseSummary(_ phases: [TrainerReviewPhase]) -> some View {
        DSLaneGroup(title: T.phasesTitle, first: true) {
            ForEach(phases) { DSLane(title: $0.name, detail: $0.text, value: $0.range) }
        }
    }

    private func expectation(_ cycle: TrainerCycleSettings) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(T.expectTitle)
            TrainerGainCost(focus: cycle.focus)
            if let fit = P.fit(cycle.focus, weeks: cycle.weeks) { caption(fit.caution) }
        }
    }

    private func reviews(_ cycle: TrainerCycleSettings, last: Day) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: T.reviewsTitle, first: true) {
                DSLane(title: T.weeklyReview, value: T.weeklyReviewValue, style: .text)
                ForEach(B.partials(plan), id: \.value) { DSLane(title: $0.title, detail: $0.detail, value: $0.value) }
                DSLane(title: T.fullReview, value: T.reviewDay(week: cycle.weeks, day: last))
            }
            if cycle.focus == .performance { caption(T.testHint) }
        }
    }

    private func lanes(_ title: String, _ items: [TrainerReviewLane]) -> some View {
        DSLaneGroup(title: title, first: true) {
            ForEach(items) { DSLane(title: $0.title, detail: $0.detail, value: $0.value) }
        }
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(title)
            Text(text).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }
}

struct TrainerReviewWeekLane: View {
    let week: TrainerReviewWeek

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(week.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(week.start).font(.caption).foregroundStyle(BrandColors.dim)
            }
            .frame(width: TrainerCyclePlanConstants.weekColumn, alignment: .leading)
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(week.sessions).font(.subheadline).foregroundStyle(BrandColors.text)
                Text(week.detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            DSLaneValue(text: week.value)
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
