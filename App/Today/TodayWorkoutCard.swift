import GarminAPI
import Insights
import SwiftUI
import TrainingCore

struct TodayWorkoutCard: View {
    let model: TodayModel
    let trainer: TrainerModel
    let pick: TodayWorkoutPick
    var legDay: StrengthLegDay?

    @State private var weather: [HourlyWeather] = []
    @State private var todayWeather: [HourlyWeather]?
    private typealias C = TodayConstants

    var body: some View {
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
        .task(id: pick.tomorrow == nil ? nil : model.today.iso) {
            guard pick.tomorrow != nil else { return }
            weather = await trainer.forecast(for: model.today.adding(days: 1))
        }
        .task(id: pick.today == nil ? nil : model.today.iso) {
            guard pick.today != nil else { return }
            todayWeather = await trainer.forecast(for: model.today)
        }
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
            case .trainer(let row):
                if row.run != nil {
                    Text(TrainerText.todayDone).font(.caption).foregroundStyle(BrandColors.accent)
                }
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
            NavigationLink(value: TodayRoute.planned(plan.id)) { CardLinkFooter(title: CardLinkConstants.workout) }
                .buttonStyle(.cardLink)
        }
    }

    @ViewBuilder
    private var contextBox: some View {
        let score = model.summary.readinessFromYesterday ? nil : model.summary.readiness?.score ?? model.fallbackScore
        if let context = TodayWorkoutContextBuilder.make(score: score, forecast: todayWeather ?? [], hour: todayHour) {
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
            if pick.tomorrow != nil, let day = TrainerHeatDayBuilder.make(
                weather: weather, longPace: trainer.plan?.paces.long, usualHour: tomorrowHour, hotSessions: model.hotSessions
            ), let usual = day.hour(day.usualHour) {
                tomorrowHeat(day, usual: usual)
            }
        }
    }

    private func tomorrowHeat(_ day: TrainerHeatDay, usual: TrainerHeatHour) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(C.workoutBestTimeTitle).font(.caption).foregroundStyle(BrandColors.dim)
                Spacer()
                Text("\(TrainerText.heatHourLabel(usual.hour, usual: true)) · \(TrainerText.temperature(usual.temperature))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(usual.heat.isHot ? BrandColors.attention : BrandColors.accent)
                    .monospacedDigit()
            }
            Text(TrainerText.heatEffect(usual, day: day, hasBlocks: hasBlocks)).font(.caption).foregroundStyle(BrandColors.dim)
            if let better = day.suggestedHour.flatMap(day.hour) {
                Text(TrainerText.heatSwapGainShort(better.hour, seconds: usual.heat.paceOffset - better.heat.paceOffset))
                    .font(.caption.weight(.semibold)).foregroundStyle(BrandColors.accent)
            }
        }
        .padding(10)
        .background(BrandColors.track, in: .dsInner)
    }

    private var tomorrowHour: Int {
        let tomorrow = model.today.adding(days: 1)
        let date = Calendar.current.date(from: DateComponents(year: tomorrow.year, month: tomorrow.month, day: tomorrow.day, hour: 12)) ?? .now
        return UsualHour.hour(for: date, long: tomorrowIsLong, runs: model.recentRuns, now: .now, calendar: .current)
    }

    private var todayHour: Int {
        UsualHour.hour(for: .now, long: todayIsLong, runs: model.recentRuns, now: .now, calendar: .current)
    }

    private var todayIsLong: Bool {
        switch pick.today {
        case .trainer(let row): row.workout.kind == .long
        case .garmin(let plan): PlanText.shape(plan) == .long
        case nil: false
        }
    }

    private var tomorrowIsLong: Bool {
        switch pick.tomorrow {
        case .trainer(let row): row.workout.kind == .long
        case .garmin(let plan): PlanText.shape(plan) == .long
        case nil: false
        }
    }

    private var hasBlocks: Bool {
        guard case .trainer(let row) = pick.tomorrow else { return false }
        return TrainerEngine.plannedPauses(of: row.workout) > 0
    }
}
