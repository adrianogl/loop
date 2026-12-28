import Foundation
import Metrics
import LoopCore
import WorkoutAnalysis

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    public static func status(
        of workout: TrainerWorkout, history: TrainerHistory, today: Day, plan: TrainerPlan? = nil, endsByHand: Bool = false
    ) -> (status: TrainerDayStatus, run: TrainerRun?) {
        let week = workout.day.isoWeekStart
        let gaveUp = workout.day >= today && workout.day <= lastEndedDay(ofWeek: week) && workout.kind != .race
            && (endsByHand || plan?.isEndedByHand(week: week) == true)
        if workout.day > today, !gaveUp { return (.planned, nil) }
        guard let run = matchedRun(for: workout, plan: plan, history: history, today: today, endsByHand: endsByHand) else {
            if workout.day == today, !gaveUp { return (.today, nil) }
            let skippable = workout.kind == .optionalEasy || workout.kind == .off
            return (skippable ? .skipped : .missed, nil)
        }
        guard workout.totalMeters > 0 else { return (.done, run) }
        if run.meters < workout.totalMeters * C.doneShare { return (.partial, run) }
        let isQuality = workout.kind == .threshold || workout.kind == .vo2max
        if isQuality, run.blocksOffTarget { return (.offTarget, run) }
        return (.done, run)
    }

    public static func matchedRun(
        for workout: TrainerWorkout, plan: TrainerPlan?, history: TrainerHistory, today: Day, endsByHand: Bool = false
    ) -> TrainerRun? {
        let own = dayRun(history.runs, on: workout.day)
        guard let plan else { return own }
        let week = workout.day.isoWeekStart
        let moved = movedRuns(plan: plan, week: week, history: history, today: matchingDay(plan, week: week, today: today, endsByHand: endsByHand))
        if isStrong(workout.kind), let run = moved[workout.day] { return run }
        if let own { return moved.values.contains { $0.day == workout.day } ? nil : own }
        return nil
    }

    public static func hostedWorkout(on day: Day, plan: TrainerPlan, history: TrainerHistory, today: Day) -> TrainerWorkout? {
        let week = day.isoWeekStart
        let moved = movedRuns(plan: plan, week: week, history: history, today: matchingDay(plan, week: week, today: today, endsByHand: false))
        guard let planned = moved.first(where: { $0.value.day == day })?.key else { return nil }
        return plan.workouts.first { $0.day == planned }
    }

    static func dayRun(_ runs: [TrainerRun], on day: Day) -> TrainerRun? {
        let sameDay = runs.filter { $0.day == day }
        guard var combined = sameDay.max(by: { $0.meters < $1.meters }) else { return nil }
        guard sameDay.count > 1 else { return combined }
        combined.combinedIds = sameDay.map(\.activityId)
        combined.meters = sameDay.reduce(0) { $0 + $1.meters }
        combined.seconds = sameDay.reduce(0) { $0 + $1.seconds }
        combined.pauses = summed(sameDay.map(\.pauses))
        combined.pausesExcludeRests = sameDay.allSatisfy(\.pausesExcludeRests)
        combined.crossingStops = summed(sameDay.map(\.crossingStops))
        combined.activeOnTarget = summed(sameDay.map(\.activeOnTarget))
        combined.activeTotal = summed(sameDay.map(\.activeTotal))
        let measured = sameDay.filter { $0.activeTotal != nil }
        let metered = measured.allSatisfy { $0.activeMeters != nil }
        combined.activeOnTargetMeters = metered ? summedMeters(measured.map(\.activeOnTargetMeters)) : nil
        combined.activeMeters = metered ? summedMeters(measured.map(\.activeMeters)) : nil
        combined.zoneSeconds = summedZones(sameDay.compactMap(\.zoneSeconds))
        return combined
    }

    static func longMiss(_ workout: TrainerWorkout, run: TrainerRun, plan: TrainerPlan) -> TrainerLongMiss {
        TrainerLongMiss(
            short: run.meters < workout.totalMeters * C.longDoneShare,
            paused: extraPauses(run, planned: plannedPauses(of: workout)) > 0,
            fadeKm: plan.longMode == .blocks && (run.activeTotal == nil || run.blocksOffTarget) ? run.fadeKm : nil
        )
    }

    private static func summed(_ values: [Int?]) -> Int? {
        let present = values.compactMap { $0 }
        return present.isEmpty ? nil : present.reduce(0, +)
    }

    private static func summedMeters(_ values: [Double?]) -> Double? {
        let present = values.compactMap { $0 }
        return present.isEmpty ? nil : present.reduce(0, +)
    }

    private static func summedZones(_ values: [[Double]]) -> [Double]? {
        guard let width = values.map(\.count).max() else { return nil }
        return (0..<width).map { index in values.reduce(0) { $0 + ($1.indices.contains(index) ? $1[index] : 0) } }
    }

    static func isStrong(_ kind: TrainerDayKind) -> Bool {
        kind == .long || kind == .threshold || kind == .vo2max
    }

    static func fits(_ run: TrainerRun, _ workout: TrainerWorkout) -> Bool {
        switch workout.kind {
        case .long: run.kind == .long
        case .threshold, .vo2max: (run.kind == .tempo || run.kind == .intervals) && hasQualityWork(run, for: workout)
        default: false
        }
    }

    private static func hasQualityWork(_ run: TrainerRun, for workout: TrainerWorkout) -> Bool {
        guard run.workPaceSeconds != nil || run.blocksPaceSeconds != nil else { return true }
        guard let pace = run.blocksPaceSeconds else { return false }
        let main = workout.steps.filter(\.isMainWork)
        let planned = main.reduce(0) { $0 + $1.meters * Double($1.repeats) }
        if let meters = run.activeMeters, planned > 0, meters < planned * C.movedQualityWorkShare { return false }
        guard let slowest = main.compactMap({ $0.paceHigh ?? $0.paceLow }).max() else { return true }
        return pace <= slowest * (1 + C.movedQualityPaceSlack)
    }

    private static func movedRuns(plan: TrainerPlan, week start: Day, history: TrainerHistory, today: Day) -> [Day: TrainerRun] {
        let days = (0..<C.daysPerWeek).map { start.adding(days: $0) }
        let planned = Dictionary(plan.workouts.filter { days.contains($0.day) }.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        let runs = history.runs.filter { days.contains($0.day) && $0.day <= today }
        var hosts = days.filter { day in
            !plan.replacedDays.contains(day) && C.moveHostKinds.contains(planned[day]?.kind ?? .off) && runs.contains { $0.day == day }
        }
        var result: [Day: TrainerRun] = [:]
        let strong = planned.values.filter { isStrong($0.kind) && $0.day <= today }.sorted { $0.day < $1.day }
        let missing = strong.filter { dayRun(runs, on: $0.day) == nil }
        let stopped = strong.filter { workout in dayRun(runs, on: workout.day).map { $0.meters < workout.totalMeters * C.doneShare } ?? false }
        for workout in missing + stopped {
            let minimum = stopped.contains(workout) ? workout.totalMeters * C.doneShare : 0
            guard let at = hosts.firstIndex(where: { day in
                runs.contains { $0.day == day && fits($0, workout) } && dayRun(runs, on: day).map { $0.meters >= minimum } == true
            }),
                  let run = dayRun(runs, on: hosts[at]) else { continue }
            result[workout.day] = run
            hosts.remove(at: at)
        }
        return result
    }

    public static func pendingTriggers(_ plan: TrainerPlan, history: TrainerHistory, today: Day) -> [TrainerTrigger] {
        var triggers: [TrainerTrigger] = []
        let oldestClose = today.isoWeekStart.adding(days: -C.pendingCloseWeeks * C.daysPerWeek)
        let renewing = plan.cycle?.continuous == true ? plan.ownWeeks.map(\.index).max() : nil
        for week in plan.weeks.sorted(by: { $0.index < $1.index })
        where (week.start >= oldestClose || week.index == renewing) && week.start < today.isoWeekStart
            && !plan.versions.contains(where: { $0.trigger == .weekEnded(week.index) }) {
            triggers.append(.weekEnded(week.index))
        }
        let oldest = today.isoWeekStart.adding(days: -C.revisitWeeksBack * C.daysPerWeek)
        for week in plan.weeks where week.start >= oldest && week.start <= today
            && plan.versions.contains(where: { $0.trigger == .weekEnded(week.index) }) {
            let end = week.start.adding(days: C.daysPerWeek)
            let late = history.runs.contains { run in
                run.day >= week.start && run.day < end && run.day <= today && !plan.processedActivityIds.contains(run.activityId)
            }
            if late || skipPending(week, plan: plan, history: history, today: today) { triggers.append(.weekRevisited(week.index)) }
        }
        return triggers
    }

    private static func skipPending(_ week: TrainerWeek, plan: TrainerPlan, history: TrainerHistory, today: Day) -> Bool {
        plan.workouts.contains { workout in
            workout.kind == .long && workout.day.isoWeekStart == week.start
                && skippedLong(workout, week: week, plan: plan, history: history, today: today)
        }
    }

    static func skippedLong(
        _ workout: TrainerWorkout, week: TrainerWeek, plan: TrainerPlan, history: TrainerHistory, today: Day, endsByHand: Bool = false
    ) -> Bool {
        let end = week.start.adding(days: C.daysPerWeek - 1)
        let oldest = today.isoWeekStart.adding(days: -C.revisitWeeksBack * C.daysPerWeek)
        let givenUp = endsByHand && workout.day <= lastEndedDay(ofWeek: week.start)
        guard workout.totalMeters > 0, givenUp || end < today, week.start >= oldest, !week.isRecovery, week.phase != .taper,
              skippedDay(of: workout, plan: plan) == nil, matchedRun(for: workout, plan: plan, history: history, today: end) == nil
        else { return false }
        return !history.runs.contains { $0.kind == .long && $0.day >= week.start && $0.day <= end }
    }

    static func skippedDay(of long: TrainerWorkout, plan: TrainerPlan) -> Day? {
        plan.skippedLongs.keys.first { $0.isoWeekStart == long.day.isoWeekStart }
    }

    static func findings(
        workouts: [TrainerWorkout], week: TrainerWeek, plan: TrainerPlan, history: TrainerHistory, today: Day, endsByHand: Bool = false
    ) -> TrainerFindings {
        var result = TrainerFindings()
        for workout in workouts where workout.day <= today || endsByHand {
            let outcome = status(of: workout, history: history, today: today, plan: plan, endsByHand: endsByHand)
            let skipped = workout.kind == .long ? skippedDay(of: workout, plan: plan) : nil
            let marked = skipped.map { plan.skippedLongs[$0] != $0 } == true
            guard let run = outcome.run else {
                if workout.kind == .long && skippedLong(workout, week: week, plan: plan, history: history, today: today, endsByHand: endsByHand) {
                    result.longPlanned = workout.totalMeters
                    result.longDone = 0
                    result.longDay = workout.day
                    result.longSkipped = true
                }
                continue
            }
            guard marked || !isProcessed(run, in: plan) else { continue }
            switch workout.kind {
            case .long:
                let miss = longMiss(workout, run: run, plan: plan)
                if marked { result.skipResolved = skipped }
                guard !miss.closed else { continue }
                result.longPlanned = workout.totalMeters
                result.longDone = run.meters
                result.longDay = workout.day
                result.longFailed = miss.short
                result.longPaused = miss.paused
                result.longFaded = miss.fadeKm != nil
                result.longReduced = run.meters < workout.totalMeters * C.longReduceShare
            case .threshold, .vo2max:
                if outcome.status == .offTarget, let on = run.activeOnTarget, let total = run.activeTotal {
                    result.misses.append(TrainerQualityMiss(kind: workout.kind, day: workout.day, onTarget: on, total: total, name: workout.name))
                }
            default:
                break
            }
        }
        return result
    }
}
