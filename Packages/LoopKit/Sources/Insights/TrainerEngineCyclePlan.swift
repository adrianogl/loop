import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerPlan {
    public var cycle: TrainerCycleSettings? { target.cycle }

    public var ownWeeks: [TrainerWeek] { weeks.filter { $0.index > 0 } }

    public var weekCount: Int { ownWeeks.count }

    public var firstDay: Day? { ownWeeks.map(\.start).min() }

    public var lastDay: Day? { ownWeeks.map(\.start).max()?.adding(days: C.daysPerWeek - 1) }
}

extension TrainerEngine {
    public static let cycleLengths = C.cycleLengths
    public static let cycleRacePaceMeters = C.cycleRacePaceMeters
    public static let cycleStartWeeksAhead = C.cycleStartWeeksAhead

    public static func defaultCycleWeeks(_ focus: TrainerFocus) -> Int { C.cycleDefaultWeeks[focus] ?? C.openHorizonWeeks }

    public static func cyclePhaseWeeks(_ settings: TrainerCycleSettings) -> [(phase: TrainerPhase, weeks: Int)] {
        guard settings.focus != .maintenance else { return [(.base, settings.weeks)] }
        let table = cyclePhaseTable(settings.weeks)
        return [(.base, table.base), (.build, table.build), (.specific, settings.weeks - table.base - table.build)]
    }

    private static func cyclePhaseTable(_ weeks: Int) -> (base: Int, build: Int) {
        C.cyclePhases[weeks] ?? (Int((Double(weeks) / 3).rounded()), Int((Double(weeks) / 3).rounded()))
    }

    static func cyclePhase(of index: Int, focus: TrainerFocus, weeks: Int) -> TrainerPhase {
        guard focus != .maintenance else { return .base }
        let table = cyclePhaseTable(weeks)
        if index <= table.base { return .base }
        return index <= table.base + table.build ? .build : .specific
    }

    public static func runCount(_ structure: [Int: TrainerDayKind]) -> Int {
        structure.values.filter { $0 != .off && $0 != .race }.count
    }

    static func cycleStep(start: Double, peak: Double, weeks: Int, runs: Int) -> Double {
        guard peak > start else { return 0 }
        let levels = max(1, min(C.cycleSteps, weeks / C.recoveryEvery - 1))
        let limit = min(
            start < C.cycleStepSmallWeekMeters ? C.cycleStepSmallMeters : C.cycleStepMeters, floorKilometers(Double(runs) * C.cycleStepPerRunMeters)
        )
        return min(limit, ceilKilometers((peak - start) / Double(levels)))
    }

    static func cycleVolume(start: Double, peak: Double, step: Double, level: Int) -> Double {
        max(start, min(peak, start + step * Double(level)))
    }

    public static func cycleVolumes(start: Double, peak: Double, weeks: Int, runs: Int) -> [Double] {
        let step = cycleStep(start: start, peak: peak, weeks: weeks, runs: runs)
        return (0..<weeks).map { offset in
            let volume = cycleVolume(start: start, peak: peak, step: step, level: offset / C.recoveryEvery)
            return offset % C.recoveryEvery == C.recoveryEvery - 1 ? roundKilometers(volume * C.recoveryVolumeShare) : volume
        }
    }

    public static func cycleReach(start: Double, peak: Double, weeks: Int, runs: Int) -> Double {
        cycleVolumes(start: start, peak: peak, weeks: weeks, runs: runs).max() ?? start
    }

    static func cycleWeeks(
        settings: TrainerCycleSettings, context: TrainerSkeletonContext, kept: [TrainerWeek], firstIndex: Int, firstStart: Day,
        startMeters: Double, runs: Int, adjustment: TrainerSkeletonAdjustment
    ) -> [TrainerWeek] {
        guard firstIndex <= settings.weeks else { return [] }
        let own = kept.filter { $0.index > 0 }
        let step = cycleStep(start: startMeters, peak: context.peakVolume, weeks: settings.weeks, runs: runs)
        var level = 0
        var lastRecovery = 0
        for week in own.sorted(by: { $0.index < $1.index }) where week.isRecovery {
            if week.lightKind == nil, week.index - lastRecovery >= C.recoveryEvery { level += 1 }
            lastRecovery = week.index
        }
        var weeks: [TrainerWeek] = []
        for index in firstIndex...settings.weeks {
            let start = firstStart.adding(days: (index - firstIndex) * C.daysPerWeek)
            let early = context.earlyLightWeeks[start]
            let scheduled = index - lastRecovery >= C.recoveryEvery
            let recovery = context.lightWeeks.contains(start) || early != nil || scheduled
            let full = cycleVolume(start: startMeters, peak: context.peakVolume, step: step, level: level)
            var volume = recovery ? roundKilometers(full * lightVolumeShare(early)) : full
            let calm = !recovery && context.calmWeeks.contains(start)
            let fatigue = early == nil ? adjustment.fatigueWeeks[start] : nil
            let base = volume
            if calm { volume = roundKilometers(volume * C.signalCalmScale) }
            if let fatigue { volume = roundKilometers(volume * fatigue) }
            var week = TrainerWeek(
                index: index, start: start, phase: cyclePhase(of: index, focus: settings.focus, weeks: settings.weeks), isRecovery: recovery,
                plannedMeters: volume, targetMeters: volume, longMeters: 0, thresholdFocus: "", vo2Focus: "", calm: calm, lightKind: early,
                baseMeters: volume == base ? nil : base, outAndBack: context.outAndBack, cycle: TrainerWeekCycle(settings),
                hills: context.hills
            )
            week.longMeters = cycleLong(week, full: settings.focus == .speed ? startMeters : full, block: level, slot: index - lastRecovery - 1)
            weeks.append(week)
            guard recovery else { continue }
            lastRecovery = index
            if early == nil, scheduled { level += 1 }
        }
        return weeks
    }

    private static func cycleLong(_ week: TrainerWeek, full: Double, block: Int, slot: Int) -> Double {
        guard let cycle = week.cycle else { return week.longMeters }
        let share = cycle.isMarathon ? C.cycleMarathonLongShare : C.cycleLongShare[cycle.focus] ?? C.longVolumeShare
        let cap = floorKilometers(full * cycleLongestShare(cycle, standard: C.cycleLongestShare, weekMeters: full))
        let wished = roundKilometers(full * share)
        let regular = isShortReference(cycle, weekMeters: full) ? min(wished, cap - C.metersPerKilometer) : wished
        if week.isRecovery { return roundKilometers(regular * (cycle.focus == .maintenance || cycle.focus == .speed ? C.cycleStableLightLongShare : C.recoveryLongShare)) }
        guard slot == C.cycleLongestSlot, C.cycleLongestFoci.contains(cycle.focus) else { return regular }
        let extra = C.cycleLongestExtraMeters[min(block, C.cycleLongestExtraMeters.count - 1)]
        return max(regular, min(regular + extra, cap))
    }

    static func isShortReference(_ cycle: TrainerWeekCycle, weekMeters: Double) -> Bool {
        cycle.focus == .performance && (cycle.referenceMeters ?? .infinity) <= C.shortRaceMeters && weekMeters > C.cycleShortReferenceWeekMeters
    }

    static func cycleLongestShare(_ cycle: TrainerWeekCycle?, standard: Double, weekMeters: Double) -> Double {
        guard let cycle else { return standard }
        if isShortReference(cycle, weekMeters: weekMeters) {
            return max(C.cycleShortReferenceWeekMeters * standard / weekMeters, C.longVolumeShare)
        }
        if cycle.isMarathon { return C.cycleMarathonLongestShare }
        return cycle.focus == .endurance ? C.cycleEnduranceLongestShare : standard
    }

    private static func cycleLightWeeks(before week: TrainerWeek, in weeks: [TrainerWeek]) -> [TrainerWeek] {
        let first = week.index - (week.number ?? 0) + 1
        return weeks.filter { $0.isRecovery && $0.index >= first && $0.index < week.index && $0.number != nil }
    }

    static func cycleSlot(of week: TrainerWeek, in weeks: [TrainerWeek]) -> Int {
        let last = cycleLightWeeks(before: week, in: weeks).map(\.index).max() ?? week.index - (week.number ?? 0)
        return max(0, week.index - last - 1)
    }

    static func cycleBlock(of week: TrainerWeek, in weeks: [TrainerWeek]) -> Int {
        cycleLightWeeks(before: week, in: weeks).count
    }

    static func cyclePreviewWeek(meters: Double, settings: TrainerCycleSettings, outAndBack: Bool) -> TrainerWeek {
        var week = TrainerWeek(
            index: 1, start: C.previewWeekStart, phase: cyclePhase(of: settings.weeks, focus: settings.focus, weeks: settings.weeks),
            isRecovery: false, plannedMeters: meters, targetMeters: meters, longMeters: 0, thresholdFocus: "", vo2Focus: "",
            outAndBack: outAndBack, cycle: TrainerWeekCycle(settings)
        )
        if settings.focus == .maintenance || settings.focus == .comeback { week.closedNumber = settings.weeks - 1 }
        week.longMeters = cycleLong(week, full: meters, block: 0, slot: 0)
        return week
    }

    public static func cycleSummaries(_ plan: TrainerPlan) -> [TrainerCycleWeekSummary] {
        plan.ownWeeks.filter { $0.cycle != nil }.sorted { $0.index < $1.index }.map { week in
            let kinds = weekStructure(plan.structure, week: week)
            let sessions = (1...C.daysPerWeek).compactMap { day -> String? in
                guard let kind = kinds[day], C.qualityKinds.contains(kind) else { return nil }
                return TrainerEngineText.cycleSessionTitle(
                    kind: cycleQualityKind(kind, week: week), session: cycleQualitySession(kind, week: week, weeks: plan.weeks, lowered: false), week: week
                )
            }
            return TrainerCycleWeekSummary(
                week: week, sessions: sessions, strongLong: strongLong(plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == week.start }),
                hillRun: isHillRunWeek(week, weeks: plan.weeks) && kinds.values.contains(.easy) ? TrainerEngineText.hillRunLabel : nil
            )
        }
    }

    static func aligningCycle(_ plan: TrainerPlan, source: TrainerPlan, today: Day) -> (plan: TrainerPlan, source: TrainerPlan)? {
        if let settings = source.cycle {
            let current = plan.weeks.first { $0.start == today.isoWeekStart }?.index ?? (plan.weeks.map(\.index).max() ?? 0) + 1
            guard current > 1, plan.cycle == nil || current > settings.weeks else { return nil }
            return (shiftingWeeks(plan, by: 1 - current), shiftingWeeks(source, by: 1 - current))
        }
        let entering = plan.weeks.contains { $0.index == 0 && $0.closedNumber == nil && $0.start >= today.isoWeekStart }
        guard plan.cycle != nil, entering || !source.cycleRecords.isEmpty else { return nil }
        func restored(_ plan: TrainerPlan) -> TrainerPlan {
            var result = shiftingWeeks(plan, by: entering ? 1 : 0)
            result.cycleNumber = 1
            result.cycleRecords = []
            return result
        }
        return (restored(plan), restored(source))
    }

    static func cycleEntry(
        settings: TrainerCycleSettings, context: TrainerSkeletonContext, kept: [TrainerWeek], from day: Day, startMeters: Double
    ) -> (lead: TrainerWeek?, firstIndex: Int, firstStart: Day) {
        let last = kept.last { $0.index > 0 }
        let monday = day.isoWeekStart
        let entered = last == nil && kept.contains { $0.start == monday }
        let enters = last == nil && day != monday && !entered
        let firstStart = enters || entered ? monday.adding(days: C.daysPerWeek) : monday
        return (enters ? cycleLeadWeek(settings: settings, start: monday, meters: startMeters, entry: day, earlierMeters: context.earlierMeters) : nil, (last?.index ?? 0) + 1, firstStart)
    }

    static func cycleLeadWeek(
        settings: TrainerCycleSettings, start: Day, meters: Double, entry: Day? = nil, earlierMeters: Double = 0
    ) -> TrainerWeek {
        let volume = roundKilometers(meters * C.recoveryVolumeShare)
        if let entry, earlierMeters > 0 {
            return TrainerWeek(
                index: 0, start: start, phase: .base, isRecovery: false, plannedMeters: entryMeters(volume, from: entry, earlierMeters: earlierMeters),
                longMeters: 0, thresholdFocus: "", vo2Focus: "", baseMeters: volume, cycle: TrainerWeekCycle(settings), firstDay: entry,
                earlierMeters: earlierMeters
            )
        }
        return TrainerWeek(
            index: 0, start: start, phase: .base, isRecovery: false, plannedMeters: volume, longMeters: 0, thresholdFocus: "", vo2Focus: "",
            cycle: TrainerWeekCycle(settings)
        )
    }

    static func cycleKind(_ kind: TrainerDayKind, week: TrainerWeek) -> TrainerDayKind {
        guard let cycle = week.cycle, kind != .off, kind != .race else { return kind }
        guard let number = week.number else { return .easy }
        switch (cycle.focus, kind) {
        case (.performance, _): return kind
        case (.volume, .vo2max), (.endurance, .vo2max): return .easy
        case (.maintenance, .threshold): return number.isMultiple(of: 2) ? .easy : kind
        case (.maintenance, .vo2max): return number.isMultiple(of: 2) ? kind : .easy
        case (.comeback, .threshold): return number > cycle.weeks / 2 ? kind : .easy
        case (.comeback, .vo2max): return .easy
        default: return kind
        }
    }

    public static func cycleSuggestedVolumes(
        focus: TrainerFocus, weeks: Int, normalMeters: Double, comfortableMeters: Double, runs: Int, restartMeters: Double? = nil
    ) -> (start: Double, peak: Double) {
        if focus != .comeback, let restartMeters {
            return cycleSuggestedVolumes(focus: focus, weeks: weeks, normalMeters: restartMeters, comfortableMeters: comfortableMeters, runs: runs)
        }
        switch focus {
        case .maintenance:
            return (normalMeters, normalMeters)
        case .comeback:
            let start = max(min(roundKilometers(normalMeters * C.cycleComebackShare), restartMeters ?? .infinity), C.metersPerKilometer)
            return (start, cycleReach(start: start, peak: normalMeters, weeks: weeks, runs: runs))
        case .performance, .volume, .endurance, .speed:
            let wished = roundKilometers(normalMeters * (C.cyclePeakShare[focus] ?? 1))
            let peak = max(normalMeters, min(wished, floorKilometers(comfortableMeters)))
            let steps = max(1, min(C.cycleSteps, weeks / C.recoveryEvery - 1))
            let bounded = steps < C.cycleSteps ? normalMeters + ceilKilometers((peak - normalMeters) / Double(C.cycleSteps)) : peak
            return (normalMeters, cycleReach(start: normalMeters, peak: bounded, weeks: weeks, runs: runs))
        }
    }
}
