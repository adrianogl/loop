import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    static func roundKilometers(_ meters: Double) -> Double {
        (meters / C.metersPerKilometer).rounded() * C.metersPerKilometer
    }

    public static func defaultPeak(from start: Double) -> Double {
        roundKilometers(start * C.defaultPeakShare)
    }

    public static func weeksToPeak(startMeters: Double, peakMeters: Double) -> Int {
        let context = TrainerSkeletonContext(
            total: C.weeksToPeakLimit, taperWeeks: 0, openEnded: true, longCap: C.fallbackLongCap, peakVolume: peakMeters
        )
        let state = TrainerSkeletonState(volume: startMeters, long: 0, stage: 0, weeksAtStage: 0, started: false)
        let weeks = buildWeeks(context: context, firstIndex: 1, firstStart: Day(year: 2000, month: 1, day: 3), state: state, adjustment: TrainerSkeletonAdjustment())
        return weeks.first { $0.targetMeters >= peakMeters && !$0.isRecovery }?.index ?? C.weeksToPeakLimit
    }

    static func roundHalfKilometers(_ meters: Double) -> Double {
        (meters / C.halfKilometer).rounded() * C.halfKilometer
    }

    static func longCap(for target: TrainerTarget) -> Double {
        guard let meters = target.distanceMeters else { return C.fallbackLongCap }
        return C.longCaps.first { meters <= $0.upTo }?.cap ?? C.fallbackLongCap
    }

    static func longCap(for target: TrainerTarget, weekMeters: Double, paces: TrainerPaces) -> Double {
        max(longCap(for: target), volumeLongCap(for: target, weekMeters: weekMeters, longPace: paces.long))
    }

    static func volumeLongCap(for target: TrainerTarget, weekMeters: Double, longPace: Double) -> Double {
        let seconds = target.distanceMeters.flatMap { meters in C.longTimeCaps.first { meters <= $0.upTo }?.seconds } ?? C.longMaximumSeconds
        return min(floorKilometers(weekMeters * C.longVolumeShare), floorKilometers(seconds / longPace * C.metersPerKilometer))
    }

    static func skeletonContext(
        target: TrainerTarget, datedWeeks: Int?, openTotal: Int, peakVolume: Double, paces: TrainerPaces, lightWeeks: [Day] = [],
        earlyLightWeeks: [Day: TrainerLightKind] = [:], calmWeeks: [Day] = [], outAndBack: Bool = false, hills: Bool = true,
        structure: [Int: TrainerDayKind] = [:], firstDay: Day? = nil, earlierMeters: Double = 0
    ) -> TrainerSkeletonContext {
        let cap = longCap(for: target)
        let byVolume: (Double) -> Double = { volumeLongCap(for: target, weekMeters: $0, longPace: paces.long) }
        guard let datedWeeks else {
            return TrainerSkeletonContext(
                total: openTotal, taperWeeks: 0, openEnded: true, longCap: cap, longCapByVolume: byVolume, peakVolume: peakVolume,
                lightWeeks: lightWeeks, earlyLightWeeks: earlyLightWeeks, calmWeeks: calmWeeks, outAndBack: outAndBack, hills: hills,
                firstDay: firstDay, earlierMeters: earlierMeters
            )
        }
        let taper = taperWeeks(for: target, structure: structure)
        return TrainerSkeletonContext(
            total: datedWeeks, taperWeeks: min(taper, datedWeeks), openEnded: false, longCap: cap, longCapByVolume: byVolume,
            peakVolume: peakVolume, lightWeeks: lightWeeks, earlyLightWeeks: earlyLightWeeks, calmWeeks: calmWeeks,
            generalWeeks: max(0, datedWeeks - blockWeeks(for: target)), outAndBack: outAndBack, hills: hills,
            firstDay: firstDay, earlierMeters: earlierMeters
        )
    }

    static func taperWeeks(for target: TrainerTarget, structure: [Int: TrainerDayKind]) -> Int {
        guard (target.distanceMeters ?? .infinity) <= C.shortRaceMeters else { return C.taperWeeks }
        guard let race = target.date?.isoWeekday, let long = (1...C.daysPerWeek).first(where: { structure[$0] == .long }), race < long else {
            return C.shortRaceTaperWeeks
        }
        return C.taperWeeks
    }

    static func blockWeeks(for target: TrainerTarget) -> Int {
        let meters = target.distanceMeters ?? 0
        return C.blockWeeksLimits.first { meters >= $0.from }?.weeks ?? C.defaultBlockWeeks
    }

    static func phase(of index: Int, in context: TrainerSkeletonContext) -> TrainerPhase {
        if index <= context.generalWeeks { return .general }
        let span = context.openEnded ? C.openHorizonWeeks : context.total - context.taperWeeks - context.generalWeeks
        if !context.openEnded && index > span + context.generalWeeks { return .taper }
        let position = context.openEnded ? (index - 1) % C.openHorizonWeeks + 1 : index - context.generalWeeks
        let base = Int((C.baseShare * Double(span)).rounded())
        let build = Int((C.buildShare * Double(span)).rounded())
        if position <= base { return .base }
        if position <= base + build { return .build }
        return .specific
    }

    public static func averageWeeklyMeters(history: TrainerHistory, today: Day) -> Double {
        let weekly = history.runs
            .filter { $0.day >= today.isoWeekStart.adding(days: -C.volumeWindowDays) && $0.day < today.isoWeekStart }
            .reduce(0.0) { $0 + $1.meters } / C.volumeWindowWeeks
        return weekly > 0 ? roundKilometers(weekly) : C.fallbackWeeklyMeters
    }

    static func initialState(history: TrainerHistory, today: Day, longCap: Double, volume: Double) -> TrainerSkeletonState {
        let longest = history.runs
            .filter { $0.kind == .long && $0.day > today.adding(days: -C.longWindowDays) && $0.day <= today }
            .map(\.meters).max() ?? 0
        let long = min(roundKilometers(max(longest, C.minimumLongMeters)), longCap)
        return TrainerSkeletonState(volume: volume, long: long, stage: 0, weeksAtStage: 0, started: false)
    }

    static func derivedState(from weeks: [TrainerWeek]) -> TrainerSkeletonState? {
        let progression = weeks.filter { !$0.isRecovery && $0.phase != .taper && $0.phase != .general }
        let whole = progression.filter { $0.firstDay == nil }
        let reached = normalPeak(weeks)
        guard let last = whole.last else {
            return progression.last.map { entry in
                TrainerSkeletonState(
                    volume: entry.skeletonMeters, long: entry.baseLongMeters ?? entry.longMeters, stage: 0, weeksAtStage: 0, started: false,
                    lastRecovery: weeks.last { $0.isRecovery }?.index, reached: reached
                )
            }
        }
        let stage = stageIndex(of: last.thresholdFocus)
        var level = 0
        for week in whole.reversed() where stageIndex(of: week.thresholdFocus) == stage {
            level += 1
        }
        return TrainerSkeletonState(
            volume: last.skeletonMeters, long: last.baseLongMeters ?? last.longMeters, stage: stage,
            weeksAtStage: min(level, C.stagesAtLevel), started: true, returning: weeks.last?.isRecovery == true,
            lastRecovery: weeks.last { $0.isRecovery }?.index, reached: reached
        )
    }

    static func normalPeak(_ weeks: [TrainerWeek]) -> Double {
        weeks.filter { $0.index > 0 && !$0.isRecovery && $0.phase != .taper }.map(\.skeletonMeters).max() ?? 0
    }

    static func stageIndex(of label: String) -> Int {
        C.thresholdBlocks.firstIndex { TrainerEngineText.stageLabel($0) == label } ?? 0
    }

    static func nextVolume(state: TrainerSkeletonState, phase: TrainerPhase, context: TrainerSkeletonContext) -> Double {
        if state.returning { return state.volume }
        let cap = context.openEnded || phase == .specific
            ? context.peakVolume
            : max(roundKilometers(context.peakVolume * C.preSpecificPeakShare), state.volume)
        let grown = max(roundKilometers(state.volume * (1 + C.weeklyGrowth)), state.volume + C.metersPerKilometer)
        return min(grown, max(cap, state.volume))
    }

    static func buildWeeks(
        context: TrainerSkeletonContext, firstIndex: Int, firstStart: Day,
        state initial: TrainerSkeletonState, adjustment: TrainerSkeletonAdjustment
    ) -> [TrainerWeek] {
        guard firstIndex <= context.total else { return [] }
        var state = initial
        var holdPending = adjustment.holdProgression
        var holdCap = adjustment.holdProgression ? adjustment.longCap : nil
        var weeks: [TrainerWeek] = []
        var lastRecovery = initial.lastRecovery ?? (firstIndex - 1) / C.recoveryEvery * C.recoveryEvery
        for index in firstIndex...context.total {
            let first = index == firstIndex
            let phase = phase(of: index, in: context)
            let start = firstStart.adding(days: (index - firstIndex) * C.daysPerWeek)
            let midweek = context.firstDay.flatMap { $0 > start && $0.isoWeekStart == start ? $0 : nil }
            let early = phase == .taper ? nil : context.earlyLightWeeks[start]
            if let held = adjustment.heldLongs[start] {
                holdPending = true
                holdCap = min(holdCap ?? held, held)
            }
            let recovery = phase != .taper && (context.lightWeeks.contains(start) || early != nil || index - lastRecovery >= C.recoveryEvery)
            if recovery { lastRecovery = index }
            var volume: Double
            var long: Double
            var stage: Int
            if phase == .taper {
                let share = C.taperShares[max(0, C.taperShares.count - 1 - (context.total - index))]
                volume = roundKilometers(min(context.peakVolume, state.reached > 0 ? state.reached : state.volume) * share)
                long = roundKilometers(state.long * share)
                stage = max(0, state.stage - 1)
            } else if recovery {
                volume = roundKilometers(state.volume * lightVolumeShare(early))
                state.returning = true
                long = roundKilometers(state.long * C.recoveryLongShare)
                stage = max(0, state.stage - 1)
            } else if phase == .general {
                if let scale = adjustment.fatigueWeeks[start] { state.volume = roundKilometers(state.volume * scale) }
                if first, let cap = adjustment.longCap { state.long = min(state.long, cap) }
                state.returning = false
                holdPending = false
                holdCap = nil
                volume = state.volume
                long = state.long
                stage = 0
            } else {
                if !state.started {
                    state.started = midweek == nil
                    state.weeksAtStage = midweek == nil ? 1 : 0
                } else if let scale = adjustment.fatigueWeeks[start] {
                    state.volume = roundKilometers(state.volume * scale)
                    state.weeksAtStage = min(C.stagesAtLevel, state.weeksAtStage + 1)
                    holdPending = false
                    holdCap = nil
                    state.returning = false
                } else if holdPending {
                    state.returning = false
                    state.weeksAtStage = min(C.stagesAtLevel, state.weeksAtStage + 1)
                    if let holdCap { state.long = min(state.long, holdCap) }
                    holdPending = false
                    holdCap = nil
                } else {
                    state.volume = nextVolume(state: state, phase: phase, context: context)
                    state.returning = false
                    state.long = min(state.long + C.longStep, context.longCap(at: state.volume))
                    if context.openEnded && index % C.recoveryEvery == 1 && state.stage == C.thresholdBlocks.count - 1 {
                        state.stage = 0
                        state.weeksAtStage = 1
                    } else if state.weeksAtStage >= C.stagesAtLevel {
                        state.stage = min(state.stage + 1, C.thresholdBlocks.count - 1)
                        state.weeksAtStage = 1
                    } else {
                        state.weeksAtStage += 1
                    }
                }
                if first, let cap = adjustment.longCap { state.long = min(state.long, cap) }
                volume = state.volume
                long = state.long
                stage = state.stage
            }
            if phase == .taper || recovery, early == nil, let scale = adjustment.fatigueWeeks[start] {
                volume = roundKilometers(volume * scale)
            }
            if first && (phase == .taper || recovery), let cap = adjustment.longCap { long = min(long, cap) }
            let calm = !recovery && phase != .taper && context.calmWeeks.contains(start)
            let normal = !recovery && phase != .taper
            if normal { state.reached = max(state.reached, volume) }
            let entry = normal && !calm ? midweek : nil
            let base = calm || entry != nil ? volume : nil
            if let entry { volume = entryMeters(volume, from: entry, earlierMeters: context.earlierMeters) }
            if calm { volume = roundKilometers(volume * C.signalCalmScale) }
            weeks.append(TrainerWeek(
                index: index, start: start, phase: phase,
                isRecovery: recovery, plannedMeters: volume, targetMeters: volume, longMeters: long,
                thresholdFocus: TrainerEngineText.stageLabel(C.thresholdBlocks[stage]), vo2Focus: "", calm: calm, lightKind: early,
                baseMeters: base, outAndBack: context.outAndBack, hills: context.hills, firstDay: entry,
                earlierMeters: entry != nil && context.earlierMeters > 0 ? context.earlierMeters : nil
            ))
        }
        return weeks
    }

    static func entryMeters(_ week: Double, from day: Day, earlierMeters: Double) -> Double {
        let share = Double(C.daysPerWeek + 1 - day.isoWeekday) / Double(C.daysPerWeek)
        return earlierMeters + max(0, min(roundKilometers(week * share), week - earlierMeters))
    }
}
