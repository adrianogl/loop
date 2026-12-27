import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerLongFinish {
    var stimulus: TrainerLongStimulus {
        switch self {
        case .progressive: .progressive
        case .fastFinish: .fastFinish
        case .marathonBlocks: .marathonBlocks
        }
    }

    func moved(by steps: Int, last: TrainerLongFinish) -> TrainerLongFinish {
        let all = Self.allCases
        let limit = all.firstIndex(of: last) ?? 0
        let index = min((all.firstIndex(of: self) ?? 0) + steps, limit)
        return all[max(index, 0)]
    }
}

extension TrainerEngine {
    static func lastLongFinish(_ cycle: TrainerWeekCycle) -> TrainerLongFinish {
        let allowsBlocks = cycle.focus == .endurance || (cycle.referenceMeters ?? 0) >= C.cycleMarathonBlockReferenceMeters
        return allowsBlocks ? .marathonBlocks : .fastFinish
    }

    static func isStrongLongWeek(_ week: TrainerWeek, weeks: [TrainerWeek]) -> Bool {
        guard let focus = week.cycle?.focus, C.cycleStrongLongFoci.contains(focus), week.number != nil, !week.isRecovery, !week.calm else { return false }
        return cycleSlot(of: week, in: weeks) == C.cycleFinishSlot
    }

    static func hasEasyDaysAfterLong(_ week: TrainerWeek, weeks: [TrainerWeek], structure: [Int: TrainerDayKind]) -> Bool {
        guard let long = structure.first(where: { $0.value == .long })?.key else { return true }
        let next = weeks.first { $0.index == week.index + 1 } ?? week
        return (1...C.cycleStrongLongEasyDays).allSatisfy { offset in
            let kinds = weekStructure(structure, week: long + offset > C.daysPerWeek ? next : week)
            return !C.qualityKinds.contains(kinds[shifted(long, by: offset)] ?? .off)
        }
    }

    static func strongLong(_ week: TrainerWeek, weeks: [TrainerWeek], long: TrainerLongPlan, today: Day) -> TrainerStrongLong? {
        guard let cycle = week.cycle else { return nil }
        let from = max(long.pendingFrom ?? today.isoWeekStart, today.isoWeekStart)
        let before = weeks.filter { $0.start >= from && $0.start < week.start && isStrongLongWeek($0, weeks: weeks) }.count
        let finish = long.finish.moved(by: before, last: lastLongFinish(cycle))
        let strongShare = week.longMeters * C.cycleFinishLongShare
        if finish == .marathonBlocks {
            let blocksShare = week.longMeters * (cycle.isMarathon ? C.cycleMarathonFinishLongShare : C.cycleFinishLongShare)
            let meters = min(floorKilometers(blocksShare / Double(C.cycleMarathonBlockRepeats)), C.cycleMarathonBlockMaximumMeters)
            if meters >= C.cycleMarathonBlockMinimumMeters {
                return TrainerStrongLong(finish: .marathonBlocks, repeats: C.cycleMarathonBlockRepeats, meters: meters)
            }
        }
        if finish == .progressive { return TrainerStrongLong(finish: .progressive, meters: 0) }
        let wished = C.cycleFinishMeters[min(cycleBlock(of: week, in: weeks), C.cycleFinishMeters.count - 1)]
        return TrainerStrongLong(finish: .fastFinish, meters: min(wished, floorKilometers(strongShare)))
    }

    static func longFinish(of workout: TrainerWorkout) -> TrainerLongFinish? {
        switch workout.variant {
        case .progressiveLong?: .progressive
        case .fastFinish?: .fastFinish
        case .marathonBlocksLong?: .marathonBlocks
        default: nil
        }
    }

    public static func strongLong(_ workout: TrainerWorkout?) -> TrainerStrongLong? {
        guard let workout, workout.kind == .long, let finish = longFinish(of: workout) else { return nil }
        if finish == .marathonBlocks {
            return workout.steps.first(where: \.isMainWork).map { TrainerStrongLong(finish: finish, repeats: $0.repeats, meters: $0.meters) }
        }
        let meters = workout.steps.filter { $0.zone == TrainerZonesConstants.marathon }.reduce(0) { $0 + $1.meters * Double($1.repeats) }
        return meters > 0 ? TrainerStrongLong(finish: finish, meters: meters) : nil
    }

    static func closeLongFinish(plan: TrainerPlan, workouts: [TrainerWorkout], history: TrainerHistory) -> TrainerLongOutcome {
        var long = plan.longPlan
        var outcome = TrainerLongOutcome(long: long)
        for workout in workouts.sorted(by: { $0.day < $1.day }) where workout.kind == .long {
            guard let finish = longFinish(of: workout),
                  let week = plan.weeks.first(where: { $0.start == workout.day.isoWeekStart }), let cycle = week.cycle,
                  let run = matchedRun(for: workout, plan: plan, history: history, today: week.start.adding(days: C.daysPerWeek - 1)),
                  !plan.processedActivityIds.contains(run.activityId) else { continue }
            let miss = longMiss(workout, run: run, plan: plan)
            var reasons: [String] = []
            if miss.short { reasons.append(T.longMissShort) }
            if miss.paused { reasons.append(T.longMissPauses) }
            if run.blocksOffTarget { reasons.append(T.longMissStrong) }
            if let fade = run.fadeKm { reasons.append(T.longMissFade(fade)) }
            if reasons.isEmpty {
                long.finishMisses = 0
                let next = finish.moved(by: 1, last: lastLongFinish(cycle))
                guard isVeryGoodLong(run), next != finish else { continue }
                long.finish = next
                outcome.sentences.append(T.longFinishAdvanced(workout.day, to: next))
            } else {
                long.finishMisses += 1
                var back: TrainerLongFinish?
                if long.finishMisses >= C.cycleFinishBackMisses {
                    long.finishMisses = 0
                    let previous = finish.moved(by: -1, last: .marathonBlocks)
                    long.finish = previous
                    if previous != finish { back = previous }
                }
                outcome.sentences.append(T.longFinishMissed(workout.day, reasons: reasons, back: back))
            }
        }
        outcome.long = long
        return outcome
    }

    static func strongLongConflict(_ byDay: [Day: TrainerWorkout], changed: Set<Day>) -> TrainerSwapConflict? {
        let longs = Set(changed.flatMap { day in (0...C.cycleStrongLongEasyDays).map { day.adding(days: -$0) } }).sorted()
        for day in longs {
            guard let long = byDay[day], longFinish(of: long) != nil else { continue }
            for offset in 1...C.cycleStrongLongEasyDays {
                let next = day.adding(days: offset)
                guard let quality = byDay[next], C.qualityKinds.contains(quality.kind), changed.contains(day) || changed.contains(next) else { continue }
                return TrainerSwapConflict(quality: quality, long: long)
            }
        }
        return nil
    }

    static func strongLongSwapWarning(_ plan: TrainerPlan, _ first: Day, _ second: Day) -> TrainerSwapWarning? {
        var byDay = Dictionary(plan.workouts.map { ($0.day, $0) }, uniquingKeysWith: { lhs, _ in lhs })
        guard var moved = byDay[first], var swapped = byDay[second] else { return nil }
        moved.day = second
        swapped.day = first
        byDay[second] = moved
        byDay[first] = swapped
        return strongLongConflict(byDay, changed: [first, second]).map { conflict in
            TrainerSwapWarning(title: T.strongLongRestTitle, text: T.strongLongRest(long: conflict.long, quality: conflict.quality))
        }
    }
}
