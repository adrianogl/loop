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

    private typealias C = TodayConstants

    var body: some View {
        if let route {
            NavigationLink(value: route) { card }
                .buttonStyle(.cardLink)
                .modifier(TodayZoomSource(namespace: zoom))
        } else {
            card
        }
    }

    private var route: TodayRoute? {
        switch pick.today {
        case .garmin(let plan): .planned(plan.id)
        case .trainer(let row): .trainerDay(row.id)
        case nil: nil
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            switch pick.today {
            case .garmin(let plan): garmin(plan)
            case .trainer(let row):
                TrainerDayLineView(line: trainer.dayLine(row), titleFont: .title3)
                if row.run == nil {
                    let steps = TrainerText.stepTimeRows(row.workout)
                    if steps.count > 1 { TrainerStepTimeList(rows: steps) }
                    contextBox
                }
            case nil: rest
            }
            if let advice = StrengthLegAdvice.text(pick.today, leg: legDay) {
                DSNotice(tone: .attention, text: advice)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            DSCardLabel(title)
            Spacer()
            switch pick.today {
            case .garmin(let plan):
                if let estimate = PlanText.estimate(plan, fallback: trainer.easyPaceBand) {
                    Text(estimate).font(.caption).foregroundStyle(BrandColors.dim)
                }
                CardLinkChevron()
            case .trainer(let row):
                if row.run != nil {
                    Text(TrainerText.todayDone).font(.caption).foregroundStyle(BrandColors.accent)
                }
                CardLinkChevron()
            case nil:
                if pick.tomorrow != nil {
                    Text(C.workoutTomorrow).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        }
    }

    private var title: String {
        switch pick.today ?? pick.tomorrow {
        case .garmin: String(format: C.workoutTitleFormat, C.planTitle, C.workoutSourceGarmin)
        case .trainer: String(format: C.workoutTitleFormat, C.planTitle, C.workoutSourceTrainer)
        case nil: !trainer.hasActivePlan ? C.planTitle : String(format: C.workoutTitleFormat, C.planTitle, C.workoutSourceTrainer)
        }
    }

    private func garmin(_ plan: PlannedWorkout) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TodayGarminPlanContent(plan: plan)
            contextBox
        }
    }

    @ViewBuilder
    private var contextBox: some View {
        let score = model.summary.readinessFromYesterday ? nil : model.summary.readiness?.score ?? model.fallbackScore
        if let context = TodayWorkoutContextBuilder.make(score: score) {
            TodayWorkoutContextView(context: context)
        }
    }

    private var rest: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.weekRuns[model.today]?.isEmpty == false ? C.runDoneTitle : TrainerText.restTitle).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
            switch pick.tomorrow {
            case .garmin(let plan):
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(C.workoutTomorrowPrefix): \(plan.title)").font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.text)
                    if let estimate = PlanText.estimate(plan, fallback: trainer.easyPaceBand) {
                        Text(estimate).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                }
            case .trainer(let row):
                let line = trainer.dayLine(row)
                VStack(alignment: .leading, spacing: 2) {
                    TrainerDayLineView(line: TrainerDayLine(title: "\(C.workoutTomorrowPrefix): \(line.title)", detail: line.detail, tags: line.tags), titleFont: .footnote)
                }
            case nil:
                Text(C.workoutNothingTomorrow).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
    }
}
