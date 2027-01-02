import GarminAPI
import Insights
import SwiftUI
import LoopCore

struct TodayWorkoutCard: View {
    let model: TodayModel
    let trainer: TrainerModel
    let pick: TodayWorkoutPick
    var legDay: StrengthLegDay?
    var zoom: Namespace.ID?
    var opensPlan = false
    @Environment(\.planZones) private var zones
    @AppStorage(GelPreferenceConstants.gramsDefaultsKey) private var gelGrams = GelPreferenceConstants.defaultGrams

    private typealias C = TodayConstants

    var body: some View {
        if opensPlan, case .trainer(let row) = shown, let url = URL(string: DeepLink.trainerDayURL(row.id)) {
            Button { DeepLinkCenter.shared.open(url) } label: { section }
                .buttonStyle(.cardLink)
        } else if let route {
            NavigationLink(value: route) { section }
                .buttonStyle(.cardLink)
        } else {
            section
        }
    }

    private var section: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            header
            card.modifier(TodayZoomSource(namespace: zoom))
        }
        .contentShape(Rectangle())
    }

    private var shown: TodayWorkoutSource? { pick.today ?? pick.tomorrow }

    private var route: TodayRoute? {
        switch shown {
        case .garmin(let plan): .planned(plan.id)
        case .trainer(let row): .trainerDay(row.id)
        case nil: nil
        }
    }

    private var header: some View {
        DSSectionHeader(
            title: pick.today == nil ? C.tomorrowTitle : C.planTitle, trailing: isDone ? DSStateTone.good.marked(C.workoutDone) : estimate,
            trailingColor: isDone ? BrandColors.accent : BrandColors.dim, showsChevron: route != nil
        )
    }

    private var isDone: Bool {
        guard case .trainer(let row) = pick.today else { return false }
        return row.run != nil
    }

    private var estimate: String? {
        switch shown {
        case .garmin(let plan):
            let time = PlannedTimeEstimate.total(plan, fallback: trainer.easyPaceBand).map(RunTimeText.range)
            return joined(plan.estimatedMeters.map(PlanText.distance), time)
        case .trainer(let row):
            return joined(TrainerText.distance(row.workout.totalMeters), row.estimate.map(RunTimeText.range))
        case nil: return nil
        }
    }

    private func joined(_ parts: String?...) -> String {
        parts.compactMap { $0 }.joined(separator: C.planDetailSeparator)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            switch shown {
            case .garmin(let plan): garmin(plan)
            case .trainer(let row) where row.run != nil: TrainerDayLineView(line: trainer.dayLine(row), titleFont: .title3)
            case .trainer(let row): loop(row.workout, tags: trainer.dayLine(row).tags)
            case nil: nothingTomorrow
            }
            if let gel { GelTodayLine(plan: gel) }
            if let advice = StrengthLegAdvice.text(trainer.prescribedSource(pick.today), leg: legDay) {
                DSStatusLine(tone: .attention, text: advice)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var gel: GelPlan? {
        switch pick.today {
        case .garmin(let plan): trainer.gelPlan(plan, grams: gelGrams)
        case .trainer(let row) where row.run == nil: trainer.gelPlan(trainer.coursed(row.workout), run: row.run, grams: gelGrams)
        default: nil
        }
    }

    @ViewBuilder
    private func garmin(_ plan: PlannedWorkout) -> some View {
        if let row = trainer.loopRow(for: plan) {
            loop(row.workout, tags: TrainerText.dayLine(row.workout, longStage: row.longStage).tags)
        } else {
            name(PlanText.title(plan.title))
            if PlanText.singleStep(plan.steps) == nil {
                PlannedShape(steps: plan.steps).frame(height: C.planShapeHeight)
            }
            summary(TodayWorkoutLineText.summary(plan.steps, zones: zones, workout: plan.title))
        }
    }

    @ViewBuilder
    private func loop(_ workout: TrainerWorkout, tags: [TrainerDayTag]) -> some View {
        name(workout.name.title)
        if workout.steps.count > 1 { TrainerShapeChart(bars: TrainerText.shapeBars(workout.steps, in: workout)) }
        summary(TodayWorkoutSummaryText.summary(workout))
        if !tags.isEmpty {
            DSFlowLayout(spacing: TrainerConstants.tagSpacing) {
                ForEach(tags) { TrainerDayTagView(tag: $0) }
            }
        }
    }

    @ViewBuilder
    private func summary(_ text: String) -> some View {
        if !text.isEmpty {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var nothingTomorrow: some View {
        Text(trainer.isHiddenDay(model.today.adding(days: 1).iso) ? TrainerVisibleWeekText.hiddenTomorrow : C.workoutNothingTomorrow)
            .font(.subheadline)
            .foregroundStyle(BrandColors.dim)
    }

    private func name(_ text: String) -> some View {
        Text(text).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
    }
}
