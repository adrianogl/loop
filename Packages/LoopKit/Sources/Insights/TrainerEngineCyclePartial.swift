import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func isPartialWeek(_ number: Int, of weeks: Int) -> Bool {
        number > 0 && number < weeks && number.isMultiple(of: C.cyclePartialEvery)
    }

    public static func cyclePartial(_ plan: TrainerPlan, week start: Day, history: TrainerHistory, today: Day) -> TrainerCyclePartial? {
        guard let week = plan.weeks.first(where: { $0.start == start }), let cycle = week.cycle, let number = week.number,
              isPartialWeek(number, of: cycle.weeks), plan.versions.contains(where: { $0.trigger == .weekEnded(week.index) }) else { return nil }
        let span = C.cyclePartialEvery * C.daysPerWeek
        let end = start.adding(days: C.daysPerWeek - 1)
        let blockStart = end.adding(days: 1 - span)
        let cycleStart = end.adding(days: 1 - number * C.daysPerWeek)
        let block = cycleReview(plan: plan, history: history, today: today, first: blockStart, last: end, endedEarly: false)
        let whole = cycleReview(plan: plan, history: history, today: today, first: cycleStart, last: end, endedEarly: false)
        let blockWeeks = plan.weeks.filter { $0.start >= blockStart && $0.start <= start }.sorted { $0.start < $1.start }
        let previousWeeks = plan.weeks.filter { $0.start >= cycleStart && $0.start < blockStart }.sorted { $0.start < $1.start }.suffix(C.cyclePartialEvery)
        let isFirst = previousWeeks.isEmpty
        let meters = cycle.referenceMeters ?? C.cycleReferencePredictionMeters
        var partial = TrainerCyclePartial(
            week: start, number: number, weeks: cycle.weeks, focus: cycle.focus, volumeShare: block.doneShare,
            quality: TrainerCycleCount(done: block.threshold.done + block.vo2.done, total: block.threshold.total + block.vo2.total),
            hasVo2: block.vo2.total > 0, runs: cycleRuns(plan, history: history, first: blockStart, last: min(today, end)),
            thresholdHeartRate: thresholdHeartRate(plan, history: history, from: blockStart, to: end, previousFrom: isFirst ? nil : blockStart.adding(days: -span)),
            predictionMeters: meters,
            prediction: predictionTrend(history, meters: meters, before: blockStart, now: end),
            readiness: averageReadiness(blockWeeks[...].suffix(isFirst ? C.cyclePartialEvery / 2 : C.cyclePartialEvery), history: history).map { now in
                TrainerCycleTrend(
                    before: averageReadiness(isFirst ? blockWeeks.prefix(C.cyclePartialEvery / 2) : previousWeeks, history: history), now: now
                )
            },
            extraLightWeeks: whole.extraLightWeeks.count
        )
        let next = number + C.cyclePartialEvery
        partial.nextReviewWeek = min(next, cycle.weeks)
        partial.choice = plan.cycleChoices.last { $0.week == start }
        guard week.index > 0, plan.endedOn == nil, plan.cycle != nil else { return partial }
        let from = choiceStart(after: end, history: history, today: today)
        guard partial.choice == nil, let target = plan.weeks.first(where: { $0.start == from && $0.index > 0 }), let startWeek = target.number,
              startWeek <= next else { return partial }
        partial.suggestion = suggestion(partial, whole: whole, plan: plan, history: history, today: today)
        partial.startWeek = partial.suggestion == nil ? nil : startWeek
        return partial
    }

    private static func suggestion(
        _ partial: TrainerCyclePartial, whole: TrainerCycleReview, plan: TrainerPlan, history: TrainerHistory, today: Day
    ) -> TrainerCycleSuggestion? {
        let fall = -(partial.readiness?.change ?? 0)
        let isShort = partial.volumeShare < C.cycleIncreaseShare
        let isTired = fall > C.cycleReadinessTolerance
        if partial.volumeShare < C.cycleDecreaseShare || fall >= C.cycleReadinessDrop || partial.extraLightWeeks >= 2 || isShort && isTired {
            let peak = chosenVolumes(plan, history: history, today: today).peak
            return .peak(from: peak, to: floorKilometers(peak * C.cycleDecreaseFactor))
        }
        let quality = TrainerCycleCount(done: whole.threshold.done + whole.vo2.done, total: whole.threshold.total + whole.vo2.total)
        guard partial.number >= C.cycleFocusChangeMinimumWeek, C.cycleStalledFoci.contains(partial.focus), !isShort, quality.total > 0,
              Double(quality.done) >= Double(quality.total) * C.cycleQualityOnTargetShare,
              let change = partial.prediction?.change, change >= 0 else { return nil }
        return .focus(from: partial.focus, to: .performance)
    }

    static func choiceStart(after end: Day, history: TrainerHistory, today: Day) -> Day {
        let next = end.adding(days: 1)
        if today < next || today == next && !history.runs.contains(where: { $0.day == today }) { return next }
        return today.isoWeekStart.adding(days: C.daysPerWeek)
    }

    private static func thresholdHeartRate(_ plan: TrainerPlan, history: TrainerHistory, from: Day, to: Day, previousFrom: Day?) -> TrainerCycleTrend? {
        func values(_ first: Day, _ last: Day) -> [Double] {
            plan.workouts.filter { $0.kind == .threshold && $0.day >= first && $0.day <= last }.sorted { $0.day < $1.day }
                .compactMap { status(of: $0, history: history, today: to, plan: plan).run?.blocksHeartRate }
        }
        func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }
        let current = values(from, to)
        if let previousFrom { return mean(current).map { TrainerCycleTrend(before: mean(values(previousFrom, from.adding(days: -1))), now: $0) } }
        return current.last.map { TrainerCycleTrend(before: current.count > 1 ? current.first : nil, now: $0) }
    }

    private static func predictionTrend(_ history: TrainerHistory, meters: Double, before: Day, now: Day) -> TrainerCycleTrend? {
        func value(_ day: Day) -> Double? {
            history.predictionSeries.filter { $0.key <= day }.max { $0.key < $1.key }
                .flatMap { $0.value.min { abs($0.key - meters) < abs($1.key - meters) }?.value }
        }
        return value(now).map { TrainerCycleTrend(before: value(before), now: $0) }
    }

    public static func deciding(
        _ plan: TrainerPlan, week: Day, suggestion: TrainerCycleSuggestion, accepted: Bool, history: TrainerHistory, today: Day, now: Date
    ) -> TrainerPlan {
        guard let settings = plan.cycle, !plan.cycleChoices.contains(where: { $0.week == week }) else { return plan }
        let isRenewal = week == plan.firstDay
        let end = isRenewal ? week.adding(days: -1) : week.adding(days: C.daysPerWeek - 1)
        let from = choiceStart(after: end, history: history, today: today)
        var result = plan
        if accepted {
            let edit: TrainerEdit
            switch suggestion {
            case .peak(_, let peak):
                edit = TrainerEdit(startMeters: min(chosenVolumes(plan, history: history, today: today).start, peak), peakMeters: peak)
            case .focus(_, let focus):
                var next = settings
                next.focus = focus
                next.referenceMeters = settings.referenceMeters ?? C.cycleReferencePredictionMeters
                next.emphasis = .long
                next.emphasisCause = nil
                var target = plan.target
                target.cycle = next
                target.name = T.focusName(focus)
                edit = TrainerEdit(target: target)
            }
            result = applyEdit(plan, edit: edit, history: history, today: from, now: now)
            guard result != plan else { return plan }
        }
        result.cycleChoices.append(TrainerCycleChoice(week: week, suggestion: suggestion, accepted: accepted, from: accepted ? from : nil))
        return result
    }

    public static func renewalSuggestion(_ plan: TrainerPlan) -> TrainerCycleSuggestion? {
        guard let settings = plan.cycle, let record = plan.cycleRecords.last, record.number == plan.cycleNumber - 1, record.focus == settings.focus,
              C.cycleRenewalSuggestionFoci.contains(settings.focus), let first = plan.firstDay,
              !plan.cycleChoices.contains(where: { $0.week == first }) else { return nil }
        return .focus(from: settings.focus, to: .performance)
    }

    public static func renewalChoiceStart(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> Day? {
        plan.firstDay.map { choiceStart(after: $0.adding(days: -1), history: history, today: today) }
    }
}
