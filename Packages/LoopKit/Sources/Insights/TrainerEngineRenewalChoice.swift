import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func currentRenewalChoice(_ plan: TrainerPlan) -> TrainerRenewalChoice? {
        plan.renewalChoice.flatMap { $0.cycle == plan.cycleNumber ? $0 : nil }
    }

    public static func renewalOffer(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerRenewalOffer? {
        guard currentRenewalChoice(plan) == nil, let record = plan.cycleRecords.last, record.number == plan.cycleNumber - 1,
              let first = plan.firstDay, plan.comeback?.offset(of: first) == nil,
              isBeforeCycle(plan, history: history, today: today) else { return nil }
        switch record.verdict {
        case .increase:
            return nil
        case .keep:
            return record.missedRuns == nil ? nil : fewerRuns(plan, history: history, today: today).map(TrainerRenewalOffer.fewerRuns)
        case .decrease:
            let start = chosenVolumes(plan, history: history, today: today).start
            return .easyWeek(TrainerEasyWeekOffer(
                meters: easyWeekMeters(start: start), cycleStart: first.adding(days: C.daysPerWeek), keptPeakMeters: record.peakMeters
            ))
        }
    }

    public static func canUndoRenewalChoice(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> Bool {
        guard currentRenewalChoice(plan) != nil, isBeforeCycle(plan, history: history, today: today) else { return false }
        guard let easyWeek = plan.weeks.first(where: { $0.index == 0 && $0.easyOnly }) else { return true }
        return !plan.versions.contains { $0.trigger == .weekEnded(easyWeek.index) }
    }

    public static func choosingRenewal(
        _ plan: TrainerPlan, option: TrainerRenewalOption, history: TrainerHistory, today: Day, now: Date
    ) -> TrainerPlan {
        guard let offer = renewalOffer(plan, history: history, today: today), let first = plan.firstDay else { return plan }
        let volumes = chosenVolumes(plan, history: history, today: today)
        var choice = TrainerRenewalChoice(cycle: plan.cycleNumber, option: option, startMeters: volumes.start, peakMeters: volumes.peak)
        choice.heldLong = plan.heldLongs[first]
        choice.cappedLong = plan.cappedLongs[first]
        var result: TrainerPlan
        switch (offer, option) {
        case (.fewerRuns(let fewer), .fewerRuns):
            choice.weekday = fewer.weekday
            var structure = plan.structure
            structure[fewer.weekday] = .off
            var preference = plan.dayPreference
            preference.runs = fewer.runs
            preference.offDays.insert(fewer.weekday)
            result = applyEdit(
                plan, edit: TrainerEdit(startMeters: fewer.startMeters, peakMeters: fewer.peakMeters, structure: structure, dayPreference: preference),
                history: history, today: first, now: now, keepsWeek: false
            )
        case (.easyWeek, .startNow):
            result = plan
        case (.easyWeek, .easyWeek):
            choice.easyWeek = first
            result = startingCycle(plan, choice: choice, from: first, addsEasyWeek: true, history: history, today: today, now: now)
        case (.easyWeek, .keepPeak):
            guard let record = plan.cycleRecords.last else { return plan }
            result = applyEdit(
                plan, edit: TrainerEdit(startMeters: record.startMeters, peakMeters: record.peakMeters), history: history, today: first, now: now
            )
        default:
            return plan
        }
        result.renewalChoice = choice
        return result
    }

    public static func undoingRenewalChoice(_ plan: TrainerPlan, history: TrainerHistory, today: Day, now: Date) -> TrainerPlan {
        guard canUndoRenewalChoice(plan, history: history, today: today), let choice = plan.renewalChoice, let first = plan.firstDay else { return plan }
        var source = plan
        source.renewalChoice = nil
        guard choice.option != .startNow else { return source }
        source.startMeters = choice.startMeters
        source.peakMeters = choice.peakMeters
        if let weekday = choice.weekday, source.structure[weekday] == .off {
            source.structure[weekday] = .easy
            source.dayPreference.runs = min(runCount(source.structure), TrainerDayPreference.runsRange.upperBound)
            source.dayPreference.offDays.remove(weekday)
        }
        return startingCycle(source, choice: choice, from: choice.easyWeek ?? first, addsEasyWeek: false, history: history, today: today, now: now)
    }

    static func missedRuns(_ review: TrainerCycleReview, runs: TrainerCycleCount) -> TrainerMissedRuns? {
        let needed = Int((Double(runs.total) * C.cycleRunsShare).rounded(.up))
        let fall = (review.readinessFirst ?? 0) - (review.readinessLast ?? review.readinessFirst ?? 0)
        guard review.verdict == .keep, runs.done < needed, review.weeks.count >= C.cycleMinimumWeeks, !review.reasons.contains(.noProgress),
              fall <= C.cycleReadinessTolerance else { return nil }
        return TrainerMissedRuns(done: runs.done, total: runs.total, needed: needed)
    }

    private static func isBeforeCycle(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> Bool {
        guard plan.cycle != nil, plan.endedOn == nil, let first = plan.firstDay else { return false }
        return choiceStart(after: first.adding(days: -1), history: history, today: today) == first
    }

    private static func fewerRuns(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerFewerRuns? {
        let runs = runCount(plan.structure)
        guard runs >= C.renewalFewerRunsMinimum, let weekday = expendableRun(plan.structure) else { return nil }
        var structure = plan.structure
        structure[weekday] = .off
        let volumes = chosenVolumes(plan, history: history, today: today)
        let peak = possiblePeak(structure: structure, peakMeters: volumes.peak, paces: plan.paces, target: plan.target)
        return TrainerFewerRuns(weekday: weekday, runs: runs - 1, startMeters: min(volumes.start, peak), peakMeters: min(volumes.peak, peak))
    }

    private static func easyWeekMeters(start: Double) -> Double { roundKilometers(start * C.recoveryVolumeShare) }

    private static func startingCycle(
        _ plan: TrainerPlan, choice: TrainerRenewalChoice, from first: Day, addsEasyWeek: Bool, history: TrainerHistory, today: Day, now: Date
    ) -> TrainerPlan {
        guard let settings = plan.cycle else { return plan }
        let cycleStart = addsEasyWeek ? first.adding(days: C.daysPerWeek) : first
        let volumes = chosenVolumes(plan, history: history, today: today)
        var source = shiftingWeeks(plan, by: addsEasyWeek ? -1 : choice.easyWeek == nil ? 0 : 1)
        source.weeks = source.weeks.filter { $0.start < first }
        source.weekOriginals = plan.weekOriginals.filter { $0.key < first }
        source.cycleChoices = plan.cycleChoices.map { decision in
            var moved = decision
            if decision.week == plan.firstDay { moved.week = cycleStart }
            return moved
        }
        source.heldLongs = choice.heldLong.map { [cycleStart: $0] } ?? [:]
        source.cappedLongs = choice.cappedLong.map { [cycleStart: $0] } ?? [:]
        source.fatigueWeeks = [:]
        if addsEasyWeek {
            var week = cycleLeadWeek(settings: settings, start: first, meters: volumes.start)
            week.easyOnly = true
            source.weeks.append(week)
        }
        let fresh = build(
            target: source.target, structure: source.structure, strength: source.strength, history: history, today: cycleStart, offset: 0,
            startMeters: volumes.start, peakMeters: volumes.peak, lightWeeks: source.lightWeeks, longMode: source.longMode, longStage: source.longStage,
            paceOverrides: source.paceOverrides, earlyLightWeeks: source.earlyLightWeeks, calmWeeks: source.calmWeeks, outAndBack: source.outAndBack,
            kept: source.weeks, hills: source.hills, longFinish: source.longPlan.finish, longPendingFrom: source.longPlan.pendingFrom
        )
        let cap = [choice.heldLong, choice.cappedLong].compactMap { $0 }.min()
        let skeleton = source.weeks + fresh.weeks.map { week in
            var capped = week
            if week.start == cycleStart, let cap { capped.longMeters = min(week.longMeters, cap) }
            return capped
        }
        var long = source.longPlan
        if long.mode == .blocks { long.evidence = longEvidence(history: history, plan: plan, today: today) }
        let from = max(first, today)
        let old = plan.workouts.filter { $0.day >= from }
        let generated = detailWorkouts(
            weeks: skeleton, structure: source.structure, paces: fresh.paces, history: history, target: source.target, today: first,
            past: plan.workouts.filter { $0.day < first }, requests: activeRequests(of: plan, today: from), peakVolume: volumes.peak, long: long, plan: plan
        ).filter { $0.day >= from }.map { workout in
            guard history.runs.contains(where: { $0.day == workout.day }) else { return workout }
            return old.first { $0.day == workout.day } ?? workout
        }
        source.workouts = plan.workouts.filter { $0.day < from }
        let workouts = source.workouts + generated
        let weeks = withPlannedMeters(
            skeleton, workouts: workouts, structure: source.structure, target: source.target, history: history, today: from, paces: fresh.paces
        )
        let reason = addsEasyWeek ? T.easyWeekAdded(cycleStart: cycleStart) : T.renewalChoiceUndone(cycleStart: cycleStart)
        let changes = groupingDistant(
            workoutChanges(old: old, new: generated, reasons: TrainerChangeReasons(override: reason)), today: from, weeks: weeks
        ) + newWeekChanges(oldEnd: old.map(\.day).max(), new: generated, weeks: weeks)
        return finish(
            source, weeks: weeks, workouts: workouts, paces: fresh.paces, processed: plan.processedActivityIds,
            trigger: .edited(TrainerEdit(startMeters: volumes.start, peakMeters: volumes.peak)), now: now, summary: reason, changes: changes
        )
    }
}
