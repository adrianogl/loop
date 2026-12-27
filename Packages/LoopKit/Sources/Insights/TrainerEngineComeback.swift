import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerComeback {
    var end: Day { start.adding(days: weeks * C.daysPerWeek) }

    func offset(of week: Day) -> Int? {
        week >= start && week < end ? start.days(until: week) / C.daysPerWeek : nil
    }

    func volume(at offset: Int) -> Double {
        let share = C.comebackStartShare + (1 - C.comebackStartShare) * Double(offset) / Double(max(weeks - 1, 1))
        return TrainerEngine.roundKilometers(normalMeters * share)
    }
}

extension TrainerEngine {
    static func skeletonWeeks(
        cycle: TrainerCycleSettings?, context: TrainerSkeletonContext, kept: [TrainerWeek], firstIndex: Int, firstStart: Day,
        startMeters: Double, runs: Int, adjustment: TrainerSkeletonAdjustment, comeback: TrainerComeback?,
        state: ([TrainerWeek]) -> TrainerSkeletonState
    ) -> [TrainerWeek] {
        func make(_ kept: [TrainerWeek], _ index: Int, _ start: Day, _ lightIndex: Int?) -> [TrainerWeek] {
            var own = adjustment
            if index != firstIndex {
                own.holdProgression = false
                own.longCap = nil
            }
            if let cycle {
                let marked = kept.map { week in
                    guard week.index == lightIndex, !week.isRecovery else { return week }
                    var light = week
                    light.isRecovery = true
                    light.lightKind = .body
                    return light
                }
                return cycleWeeks(
                    settings: cycle, context: context, kept: marked, firstIndex: index, firstStart: start, startMeters: startMeters, runs: runs,
                    adjustment: own
                )
            }
            var reached = state(kept)
            if let comeback { reached.taperVolume = min(comeback.normalMeters, context.peakVolume) }
            if let lightIndex { reached.lastRecovery = max(reached.lastRecovery ?? 0, lightIndex) }
            return buildWeeks(context: context, firstIndex: index, firstStart: start, state: reached, adjustment: own)
        }
        guard let comeback else { return make(kept, firstIndex, firstStart, nil) }
        let step = cycle.map { cycleStep(start: startMeters, peak: context.peakVolume, weeks: $0.weeks, runs: runs) }
        return comebackWeeks(
            TrainerComebackContext(comeback: comeback, skeleton: context, fatigueWeeks: adjustment.fatigueWeeks, cycleStep: step),
            kept: kept, firstIndex: firstIndex, firstStart: firstStart, make: make
        )
    }

    static func findComeback(_ plan: TrainerPlan, history: TrainerHistory, next: Day, today: Day) -> TrainerComebackFinding {
        guard let syncedOn = history.syncedOn, let firstRun = history.runs.map(\.day).min() else { return .unknown }
        let runWeeks = Set(history.runs.map(\.day.isoWeekStart))
        let limit = firstRun.isoWeekStart
        var last = next.adding(days: -C.daysPerWeek)
        while last > limit {
            let previous = last.adding(days: -C.daysPerWeek)
            if !runWeeks.contains(last), !runWeeks.contains(previous) { break }
            last = previous
        }
        guard last > limit, plan.weeks.contains(where: { $0.start == last }), last >= firstPlannedDay(plan, today: last).isoWeekStart else { return .none }
        guard syncedOn >= min(last.adding(days: C.daysPerWeek - 1), today) else { return .unknown }
        var first = last
        while !runWeeks.contains(first.adding(days: -C.daysPerWeek)) { first = first.adding(days: -C.daysPerWeek) }
        let empty = first.days(until: last) / C.daysPerWeek + 1
        guard empty >= C.comebackMinimumEmptyWeeks else { return .none }
        let ongoing = plan.comeback.flatMap { $0.start < last.adding(days: C.daysPerWeek) && $0.end > first ? $0 : nil }
        return .found(TrainerComeback(
            start: last.adding(days: C.daysPerWeek), weeks: C.comebackDurations.first { empty <= $0.upTo }?.weeks ?? C.comebackLongestDuration,
            emptyWeeks: empty, normalMeters: ongoing?.normalMeters ?? normalWeeklyMeters(history: history, today: first, plan: plan).meters,
            longMeters: ongoing?.longMeters ?? longBefore(first, history: history, plan: plan)
        ))
    }

    private static func longBefore(_ day: Day, history: TrainerHistory, plan: TrainerPlan) -> Double {
        let before = history.runs.filter { $0.day < day }
        let lighter = Set(plan.weeks.filter { $0.isRecovery || $0.calm || $0.phase == .taper }.map(\.start))
        let longs = before.filter { $0.kind == .long }.sorted { $0.day < $1.day }
        if let long = longs.last(where: { !lighter.contains($0.day.isoWeekStart) }) ?? longs.last { return long.meters }
        return before.filter { $0.day >= day.adding(days: -C.comebackLongWindowDays) }.map(\.meters).max() ?? 0
    }

    static func updatingComeback(_ plan: TrainerPlan, history: TrainerHistory, next: Day, today: Day) -> TrainerPlan {
        var result = plan
        switch findComeback(plan, history: history, next: next, today: today) {
        case .unknown:
            return result
        case .none:
            if let current = plan.comeback, current.end > next { result.comeback = nil }
            return result
        case .found(let comeback):
            guard comeback.end > next, comeback != plan.comeback else { return result }
            result.comeback = comeback
            result.heldLongs = [:]
            result.cappedLongs = [:]
            result.fatigueWeeks = [:]
            let gap = comeback.start.adding(days: -comeback.emptyWeeks * C.daysPerWeek)
            let missed = plan.workouts.filter { $0.kind == .long && $0.day >= gap && $0.day < comeback.start }.map(\.day)
            result.skippedLongs = Dictionary((Array(plan.skippedLongs.keys) + missed).map { ($0, $0) }, uniquingKeysWith: { first, _ in first })
            return result
        }
    }

    static func comebackWeeks(
        _ context: TrainerComebackContext, kept: [TrainerWeek], firstIndex: Int, firstStart: Day,
        make: (_ kept: [TrainerWeek], _ firstIndex: Int, _ firstStart: Day, _ lightIndex: Int?) -> [TrainerWeek]
    ) -> [TrainerWeek] {
        let comeback = context.comeback
        let reached = kept.last { $0.index > 0 && isProgressionWeek($0) && $0.phase != .general }?.thresholdFocus
        let ramp = make(kept, firstIndex, firstStart, nil).filter { $0.start < comeback.end }.map { returning($0, context: context, focus: reached) }
        let before = kept + ramp
        let lightIndex = before.last { comeback.offset(of: $0.start) != nil }?.index
        let later = make(before, firstIndex + ramp.count, firstStart.adding(days: ramp.count * C.daysPerWeek), lightIndex)
        return ramp + limitingGrowth(later, before: before, context: context)
    }

    private static func returning(_ week: TrainerWeek, context: TrainerComebackContext, focus: String?) -> TrainerWeek {
        guard let offset = context.comeback.offset(of: week.start) else { return week }
        let lightBefore = context.skeleton.lightWeeks.filter { $0 >= context.comeback.start && $0 < week.start }.count
        let step = max(0, offset - lightBefore)
        let volume = min(context.comeback.volume(at: step), context.skeleton.peakVolume)
        let longShare = week.longMeters / max(week.targetMeters, 1)
        var result = week
        if week.phase == .taper || week.isRecovery && context.skeleton.lightWeeks.contains(week.start) {
            let previous = min(context.comeback.volume(at: max(0, step - 1)), context.skeleton.peakVolume)
            let limit = week.phase == .taper ? volume : roundKilometers(previous * lightVolumeShare(week.lightKind))
            guard limit < week.targetMeters else { return week }
            result.targetMeters = limit
        } else {
            let scale = (week.calm ? C.signalCalmScale : 1) * (context.fatigueWeeks[week.start] ?? 1)
            result.targetMeters = roundKilometers(volume * scale)
            result.baseMeters = scale == 1 ? nil : volume
            result.isRecovery = false
            result.lightKind = nil
            result.easyOnly = offset == 0
            result.calm = week.calm || offset == 0
            if week.cycle == nil {
                if week.phase == .specific { result.phase = .build }
                if let focus { result.thresholdFocus = focus }
            }
        }
        result.plannedMeters = result.targetMeters
        result.longMeters = roundKilometers(longShare * result.targetMeters)
        return result
    }

    private static func limitingGrowth(_ weeks: [TrainerWeek], before: [TrainerWeek], context: TrainerComebackContext) -> [TrainerWeek] {
        var full: Double?
        var block: Double?
        func limit() -> Double? {
            guard let full else { return nil }
            guard let step = context.cycleStep, step > 0 else { return max(roundKilometers(full * (1 + C.weeklyGrowth)), full + C.metersPerKilometer) }
            return (block ?? full) + step
        }
        func track(_ week: TrainerWeek) {
            if week.isRecovery { block = full } else if week.phase != .taper { full = week.skeletonMeters }
        }
        for week in before where week.start >= context.comeback.start && week.number != nil {
            track(week)
            if context.comeback.offset(of: week.start) != nil { block = full }
        }
        return weeks.map { week in
            guard let full, let cap = limit(), week.phase != .taper else { return week }
            var result = week
            let volume = week.isRecovery ? min(week.targetMeters, roundKilometers(full * lightVolumeShare(week.lightKind))) : min(week.skeletonMeters, cap)
            if volume < (week.isRecovery ? week.targetMeters : week.skeletonMeters) {
                let scale = week.targetMeters / max(week.skeletonMeters, 1)
                result.targetMeters = week.isRecovery ? volume : roundKilometers(volume * scale)
                result.baseMeters = week.baseMeters == nil ? nil : volume
                result.plannedMeters = result.targetMeters
                result.longMeters = roundKilometers(week.longMeters / max(week.targetMeters, 1) * result.targetMeters)
            }
            track(result)
            return result
        }
    }

    static func cappingComebackLongs(_ weeks: [TrainerWeek], comeback: TrainerComeback?, kept: [TrainerWeek], history: TrainerHistory, today: Day) -> [TrainerWeek] {
        guard let comeback else { return weeks }
        var planned = kept.filter { $0.start >= today.isoWeekStart }.map { (start: $0.start, meters: $0.longMeters) }
        return weeks.map { week in
            guard week.start >= comeback.start else { return week }
            let from = week.start.adding(days: -C.comebackLongWindowDays)
            let done = history.runs.filter { $0.day >= from && $0.day < week.start }.map(\.meters).max()
            let ahead = planned.filter { $0.start >= from }.map(\.meters).max()
            let longest = [done, ahead].compactMap { $0 }.max()
            var result = week
            defer { planned.append((week.start, result.longMeters)) }
            if week.start >= comeback.end, (longest ?? 0) >= comeback.longMeters { return week }
            let cap = longest.map(grownLong) ?? roundKilometers(comeback.longMeters * C.comebackLongShare)
            guard cap > 0, cap < week.longMeters else { return week }
            result.longMeters = week.outAndBack ? max(floorRun(cap, unit: C.outAndBackUnitMeters), C.outAndBackUnitMeters) : cap
            result.baseLongMeters = nil
            result.returning = true
            return result
        }
    }

    static func comebackIsOver(
        _ comeback: TrainerComeback, limited: [TrainerWeek], full: [TrainerWeek], history: TrainerHistory, next: Day
    ) -> Bool {
        guard next >= comeback.end, limited.map(\.targetMeters) == full.map(\.targetMeters) else { return false }
        if next >= comeback.end.adding(days: C.comebackLimitBlocks * C.recoveryEvery * C.daysPerWeek) { return true }
        let from = next.adding(days: -C.comebackLongWindowDays)
        return history.runs.contains { $0.day >= from && $0.day < next && $0.meters >= comeback.longMeters }
    }

    private static func grownLong(_ meters: Double) -> Double {
        let grown = meters * C.comebackLongGrowth
        let whole = floorKilometers(grown)
        return whole > meters ? whole : (grown / C.halfKilometer).rounded(.down) * C.halfKilometer
    }

    static func comebackSentence(old: TrainerComeback?, new: TrainerComeback?, weeks: [TrainerWeek], next: Day) -> String? {
        guard let new else { return old.map { $0.end > next } == true ? T.comebackCancelled : nil }
        guard let offset = new.offset(of: next), let meters = weeks.first(where: { $0.start == next }).map({ roundKilometers($0.plannedMeters) }) else { return nil }
        if new == old { return T.comebackProgress(new, number: offset + 1, meters: meters) }
        return offset == 0 ? T.comebackStarted(new, meters: meters) : T.comebackResumed(new, number: offset + 1, meters: meters)
    }
}
