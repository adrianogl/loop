import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func suggestedStructure(
        _ preference: TrainerDayPreference
    ) -> [Int: TrainerDayKind] {
        let long = preference.longDay
        let free = (1...C.daysPerWeek).filter { $0 != long && !preference.offDays.contains($0) }
        let runs = min(max(preference.runs, TrainerDayPreference.runsRange.lowerBound), TrainerDayPreference.runsRange.upperBound)
        let count = min(runs - 1, free.count)
        let qualityCount = min(count + 1 > C.singleQualityRuns ? 2 : 1, count)
        var best: (cost: Int, runs: [Int], quality: [Int])?
        for runDays in combinations(free, count) {
            for quality in combinations(runDays, qualityCount) {
                let cost = suggestionCost(runs: runDays, quality: quality, long: long)
                if best.map({ cost < $0.cost }) ?? true { best = (cost, runDays, quality) }
            }
        }
        var structure = Dictionary(uniqueKeysWithValues: (1...C.daysPerWeek).map { ($0, TrainerDayKind.off) })
        structure[long] = .long
        guard let best else { return structure }
        let easy = best.runs.filter { !best.quality.contains($0) }
        for day in easy { structure[day] = .easy }
        let ordered = best.quality.sorted { offset($0, from: long) < offset($1, from: long) }
        for (index, day) in ordered.enumerated() { structure[day] = index == 0 ? .threshold : .vo2max }
        if preference.optional, let day = C.optionalOffsets.lazy.map({ shifted(long, by: $0) }).first(where: easy.contains) {
            structure[day] = .optionalEasy
        }
        return structure
    }

    public static func dayWarnings(
        structure: [Int: TrainerDayKind], strength: [TrainerStrengthSession], peakMeters: Double, paces: TrainerPaces,
        target: TrainerTarget
    ) -> [TrainerDayWarning] {
        let kinds = (1...C.daysPerWeek).map { structure[$0] ?? .off }
        func kind(_ day: Int) -> TrainerDayKind { kinds[day - 1] }
        var warnings: [TrainerDayWarning] = []
        for day in 1...C.daysPerWeek {
            let next = shifted(day, by: 1)
            guard C.strongKinds.contains(kind(day)), C.strongKinds.contains(kind(next)) else { continue }
            let text: String
            if kind(next) == .long && C.qualityKinds.contains(kind(day)) {
                text = T.eveOfLongWarning(kind(day))
            } else if kind(day) == .long && C.qualityKinds.contains(kind(next)) {
                text = T.afterLongWarning(kind(next))
            } else {
                text = T.strongInARowWarning(kind(day), kind(next))
            }
            warnings.append(TrainerDayWarning(days: [day, next], text: text))
        }
        let legDays = legStrengthDays(strength)
        for day in 1...C.daysPerWeek where C.qualityKinds.contains(kind(day)) {
            let before = shifted(day, by: -1)
            guard legDays.contains(before) else { continue }
            warnings.append(TrainerDayWarning(days: [day], text: T.afterLegStrengthWarning(kind(day), weekday: before), isSoft: true))
        }
        if !kinds.contains(.off) { warnings.append(TrainerDayWarning(days: [], text: T.noRestWarning)) }
        let peak = roundKilometers(peakMeters)
        let possible = possiblePeak(structure: structure, peakMeters: peak, paces: paces, target: target)
        if possible < peak {
            warnings.append(volumeWarning(structure: structure, possible: possible, peak: peak, paces: paces, target: target))
        }
        let minimum = minimumWeek(structure: structure, meters: peak, paces: paces, target: target)
        if minimum > peak {
            let runs = kinds.filter { $0 != .off }.count
            warnings.append(TrainerDayWarning(days: [], text: T.minimumVolumeWarning(runs: runs, minimum: minimum, peak: peak)))
        }
        return warnings
    }

    static func volumeWarning(
        structure: [Int: TrainerDayKind], possible: Double, peak: Double, paces: TrainerPaces, target: TrainerTarget
    ) -> TrainerDayWarning {
        func reachable(_ structure: [Int: TrainerDayKind], _ target: TrainerTarget) -> Double {
            possiblePeak(structure: structure, peakMeters: peak, paces: paces, target: target)
        }
        if structure.values.contains(.optionalEasy), reachable(fixingOptional(structure), target) > possible {
            return TrainerDayWarning(days: [], text: T.optionalVolumeWarning(possible: possible, peak: peak), fix: .fixedRun)
        }
        var longer = target
        longer.allowsLongerEasyRuns = true
        if !target.allowsLongerEasyRuns, offersLongerEasyRuns(structure), reachable(structure, longer) > possible {
            return TrainerDayWarning(days: [], text: T.easyVolumeWarning(possible: possible, peak: peak), fix: .longerEasyRuns)
        }
        let runs = runCount(structure)
        let next = (1...C.daysPerWeek).first { (structure[$0] ?? .off) == .off }.map { day in
            var wider = structure
            wider[day] = .easy
            return reachable(wider, target)
        }
        return TrainerDayWarning(days: [], text: T.volumeWarning(runs: runs, possible: possible, peak: peak, nextPossible: next))
    }

    public static func offersLongerEasyRuns(_ structure: [Int: TrainerDayKind]) -> Bool {
        runCount(structure) >= C.easyLongerMinimumRuns
    }

    public static func fixingOptional(_ structure: [Int: TrainerDayKind]) -> [Int: TrainerDayKind] {
        structure.mapValues { $0 == .optionalEasy ? .easy : $0 }
    }

    public static func peakWeekMeters(
        structure: [Int: TrainerDayKind], peakMeters: Double, paces: TrainerPaces, target: TrainerTarget, outAndBack: Bool = false
    ) -> [Int: Double] {
        let week = previewWeek(meters: roundKilometers(peakMeters), paces: paces, target: target, structure: structure, outAndBack: outAndBack)
        let share = easyShare(
            week: week, weeks: [week], target: target, structure: structure.mapValues { cycleKind($0, week: week) }, history: TrainerHistory(runs: []),
            today: week.start, paces: paces
        )
        var meters: [Int: Double] = [:]
        for day in 1...C.daysPerWeek {
            let kind = cycleKind(structure[day] ?? .off, week: week)
            meters[day] = switch kind {
            case .easy: easyMeters(weekday: day, share: share)
            case .optionalEasy: share.optional
            case .long: week.longMeters
            case .threshold, .vo2max:
                qualityMeters(qualitySession(kind, week: week, weeks: [week], target: target, paces: paces, lowered: false))
            case .off, .race: 0
            }
        }
        return meters
    }

    public static func possiblePeak(
        structure: [Int: TrainerDayKind], peakMeters: Double, paces: TrainerPaces, target: TrainerTarget
    ) -> Double {
        var meters = roundKilometers(peakMeters)
        while meters > C.metersPerKilometer && capacity(structure: structure, meters: meters, paces: paces, target: target) < meters {
            meters -= C.metersPerKilometer
        }
        return meters
    }

    public static func alternatesQuality(_ structure: [Int: TrainerDayKind]) -> Bool {
        let kinds = (1...C.daysPerWeek).map { structure[$0] ?? .off }
        return kinds.filter { $0 != .off }.count <= C.singleQualityRuns && kinds.filter(C.qualityKinds.contains).count == 1
    }

    public static func qualityPerWeek(_ structure: [Int: TrainerDayKind]) -> Int {
        (1...C.daysPerWeek).filter { C.qualityKinds.contains(structure[$0] ?? .off) }.count
    }

    static func weekStructure(_ structure: [Int: TrainerDayKind], index: Int) -> [Int: TrainerDayKind] {
        guard index.isMultiple(of: 2), alternatesQuality(structure) else { return structure }
        return structure.mapValues { kind in
            switch kind {
            case .threshold: .vo2max
            case .vo2max: .threshold
            default: kind
            }
        }
    }

    static func easyLimit(paces: TrainerPaces, target: TrainerTarget) -> Double {
        floorKilometers(target.easyMaximumSeconds / paces.easy * C.metersPerKilometer)
    }

    static func easyMinimum(paces: TrainerPaces) -> Double {
        ceilKilometers(C.easyMinimumSeconds / paces.easy * C.metersPerKilometer)
    }

    static func easyMinimum(paces: TrainerPaces, week: TrainerWeek) -> Double {
        guard let cycle = week.cycle, cycle.focus != .comeback, !week.isRecovery, week.number != nil else { return easyMinimum(paces: paces) }
        return ceilKilometers(C.cycleEasyMinimumSeconds / paces.easy * C.metersPerKilometer)
    }

    static func optionalLimit(paces: TrainerPaces) -> Double {
        max(floorKilometers(C.optionalMaximumSeconds / paces.easy * C.metersPerKilometer), easyMinimum(paces: paces))
    }

    static func longLimit(weekMeters: Double, paces: TrainerPaces, share: Double = C.longWeekShare) -> Double {
        min(floorKilometers(C.longMaximumSeconds / paces.long * C.metersPerKilometer), floorKilometers(weekMeters * share))
    }

    static func sizedLong(_ meters: Double, weekMeters: Double, paces: TrainerPaces, share: Double = C.longWeekShare) -> Double {
        max(min(meters, longLimit(weekMeters: weekMeters, paces: paces, share: share)), min(meters, C.shortestLongMeters))
    }

    static func cappedQuality(_ session: TrainerQualitySession, weekMeters: Double) -> TrainerQualitySession {
        let cap: Double
        switch (session.kind, session.method) {
        case (.threshold, .cruiseIntervals), (.threshold, .tempo): cap = weekMeters * C.thresholdWeekShare
        case (.vo2max, .intervals): cap = min(weekMeters * C.vo2WeekShare, C.vo2MaximumWorkMeters)
        default: return session
        }
        var blocks = session.blocks
        func work() -> Double { blocks.reduce(0.0) { $0 + Double($1.repeats) * $1.meters } }
        func repeats() -> Int { blocks.reduce(0) { $0 + $1.repeats } }
        while work() > cap, repeats() > C.minimumQualityRepeats, let last = blocks.indices.last {
            if blocks[last].repeats > 1 { blocks[last].repeats -= 1 } else { blocks.removeLast() }
        }
        if work() > cap {
            if repeats() == 1, let only = blocks.first {
                blocks = [TrainerQualityBlock(repeats: 1, meters: min(only.meters, max(floorKilometers(cap), C.minimumTempoMeters)))]
            } else {
                let size = max((cap / Double(C.minimumQualityRepeats) / C.halfKilometer).rounded(.down) * C.halfKilometer, C.minimumQualityBlockMeters)
                blocks = [TrainerQualityBlock(repeats: C.minimumQualityRepeats, meters: min(size, blocks.map(\.meters).max() ?? size))]
            }
        }
        return TrainerQualitySession(kind: session.kind, method: session.method, blocks: blocks, closing: session.closing, variant: session.variant)
    }

    static func longestLongs(
        _ weeks: [TrainerWeek], structure: [Int: TrainerDayKind], target: TrainerTarget, history: TrainerHistory, today: Day, paces: TrainerPaces,
        kept: [TrainerWeek] = []
    ) -> [TrainerWeek] {
        let all = kept + weeks
        let timeCap = floorKilometers(C.longMaximumSeconds / paces.long * C.metersPerKilometer)
        var normals: [Double] = []
        for week in kept { recordLong(week, in: &normals) }
        return weeks.map { week in
            var sized = week
            defer { recordLong(sized, in: &normals) }
            let kinds = weekStructure(structure, week: week)
            guard kinds.values.contains(.long) else { return sized }
            var cap = timeCap
            if week.isRecovery, let last = normals.last, let shortest = normals.min() {
                let rested = min(roundKilometers(last * C.recoveryLongShare), shortest - C.metersPerKilometer)
                sized.longMeters = max(rested, C.shortestLongMeters)
                cap = sized.longMeters
            }
            sized.longMeters = min(sized.longMeters, max(C.shortestLongMeters, floorKilometers(longRoomAtShortest(
                week: sized, weeks: all, structure: kinds, target: target, paces: paces
            ))))
            while sized.longMeters < cap, sized.longMeters < longestOtherRun(
                week: sized, weeks: all, structure: kinds, target: target, history: history, today: today, paces: paces
            ) {
                sized.longMeters = min(floorKilometers(sized.longMeters) + C.metersPerKilometer, cap)
            }
            return sized
        }
    }

    private static func recordLong(_ week: TrainerWeek, in normals: inout [Double]) {
        if isProgressionWeek(week) { normals.append(week.longMeters) } else { normals = [] }
    }

    private static func longRoomAtShortest(
        week: TrainerWeek, weeks: [TrainerWeek], structure: [Int: TrainerDayKind], target: TrainerTarget, paces: TrainerPaces
    ) -> Double {
        structure.values.reduce(week.openMeters) { room, kind in
            switch kind {
            case .easy, .optionalEasy: room - shortestEasy(paces: paces, week: week)
            case .threshold, .vo2max:
                room - qualityBudgetMeters(qualitySession(kind, week: week, weeks: weeks, target: target, paces: paces, lowered: false))
            case .long, .off, .race: room
            }
        }
    }

    static func shortestEasy(paces: TrainerPaces, week: TrainerWeek) -> Double {
        min(easyMinimum(paces: paces, week: week), C.shortestEasyMeters)
    }

    static func longestOtherRun(
        week: TrainerWeek, weeks: [TrainerWeek], structure: [Int: TrainerDayKind], target: TrainerTarget, history: TrainerHistory,
        today: Day, paces: TrainerPaces
    ) -> Double {
        let share = easyShare(week: week, weeks: weeks, target: target, structure: structure, history: history, today: today, paces: paces, followsLong: false)
        return structure.values.reduce(0.0) { longest, kind in
            let meters: Double = switch kind {
            case .easy: max(share.meters, share.first ?? 0, share.mediumLong ?? 0) + C.easyLongGapMeters
            case .optionalEasy: share.optional + C.easyLongGapMeters
            case .threshold, .vo2max: qualityBudgetMeters(qualitySession(kind, week: week, weeks: weeks, target: target, paces: paces, lowered: false))
            case .long, .off, .race: 0
            }
            return max(longest, meters)
        }
    }

    static func sizedWeeks(_ weeks: [TrainerWeek], paces: TrainerPaces) -> [TrainerWeek] {
        weeks.map { week in
            var sized = week
            sized.longMeters = sizedLong(
                week.longMeters, weekMeters: week.skeletonMeters, paces: paces,
                share: cycleLongestShare(week.cycle, standard: C.longWeekShare, weekMeters: week.skeletonMeters)
            )
            return sized
        }
    }

    static func floorKilometers(_ meters: Double) -> Double {
        (meters / C.metersPerKilometer).rounded(.down) * C.metersPerKilometer
    }

    static func ceilKilometers(_ meters: Double) -> Double {
        (meters / C.metersPerKilometer).rounded(.up) * C.metersPerKilometer
    }

    static func shifted(_ weekday: Int, by days: Int) -> Int {
        ((weekday - 1 + days) % C.daysPerWeek + C.daysPerWeek) % C.daysPerWeek + 1
    }

    private static func offset(_ weekday: Int, from long: Int) -> Int {
        (weekday - long + C.daysPerWeek) % C.daysPerWeek
    }

    static func expendableRun(_ structure: [Int: TrainerDayKind]) -> Int? {
        let long = (1...C.daysPerWeek).first { structure[$0] == .long } ?? TrainerDayPreference.standard.longDay
        return (1...C.daysPerWeek).filter { structure[$0] == .easy }.max { rank($0, long: long, in: C.easyOffsets) < rank($1, long: long, in: C.easyOffsets) }
    }

    private static func rank(_ weekday: Int, long: Int, in offsets: [Int]) -> Int {
        offsets.firstIndex { shifted(long, by: $0) == weekday } ?? offsets.count
    }

    private static func legStrengthDays(_ strength: [TrainerStrengthSession]) -> Set<Int> {
        Set(strength.filter { C.legGroups.contains($0.group) || $0.legLoad == .heavy }.map(\.weekday))
    }

    private static func suggestionCost(runs: [Int], quality: [Int], long: Int) -> Int {
        let strong = Set(quality + [long])
        let inARow = strong.filter { strong.contains(shifted($0, by: 1)) }.count
        let together = quality.filter { quality.contains(shifted($0, by: 1)) }.count
        let eve = quality.filter { shifted($0, by: 1) == long }.count
        let qualityRank = quality.reduce(0) { $0 + rank($1, long: long, in: C.qualityOffsets) }
        let easyRank = runs.filter { !quality.contains($0) }.reduce(0) { $0 + rank($1, long: long, in: C.easyOffsets) }
        return (inARow + eve + together * C.strongTogetherWeight) * C.ruleBreakCost + qualityRank * C.qualityRankWeight + easyRank
    }

    private static func combinations(_ items: [Int], _ size: Int) -> [[Int]] {
        guard size > 0 else { return [[]] }
        guard items.count >= size, let first = items.first else { return [] }
        let rest = Array(items.dropFirst())
        return combinations(rest, size - 1).map { [first] + $0 } + combinations(rest, size)
    }

    private static func previewWeek(
        meters: Double, paces: TrainerPaces, target: TrainerTarget, structure: [Int: TrainerDayKind] = [:], outAndBack: Bool = false
    ) -> TrainerWeek {
        if let cycle = target.cycle { return cyclePreviewWeek(meters: meters, settings: cycle, outAndBack: outAndBack) }
        let week = TrainerWeek(
            index: 1, start: C.previewWeekStart, phase: .specific, isRecovery: false, plannedMeters: meters,
            longMeters: sizedLong(longCap(for: target, weekMeters: meters, paces: paces), weekMeters: meters, paces: paces),
            thresholdFocus: T.stageLabel(C.thresholdBlocks[C.thresholdBlocks.count - 1]), vo2Focus: "", outAndBack: outAndBack
        )
        let longest = longestLongs([week], structure: structure, target: target, history: TrainerHistory(runs: []), today: week.start, paces: paces)
        return evenLongs(longest, paces: paces)[0]
    }

    static func minimumWeek(structure: [Int: TrainerDayKind], meters: Double, paces: TrainerPaces, target: TrainerTarget) -> Double {
        let week = previewWeek(meters: meters, paces: paces, target: target, structure: structure)
        let easy = shortestEasy(paces: paces, week: week)
        return (1...C.daysPerWeek).reduce(0.0) { total, day in
            let kind = cycleKind(structure[day] ?? .off, week: week)
            let meters: Double = switch kind {
            case .easy, .optionalEasy: easy
            case .long: max(week.longMeters, easy + C.easyLongGapMeters)
            case .threshold, .vo2max: qualityBudgetMeters(qualitySession(kind, week: week, weeks: [week], target: target, paces: paces, lowered: false))
            case .off, .race: 0
            }
            return total + meters
        }
    }

    static func capacity(
        structure: [Int: TrainerDayKind], meters: Double, paces: TrainerPaces, target: TrainerTarget, easySeconds: Double? = nil
    ) -> Double {
        let week = previewWeek(meters: meters, paces: paces, target: target, structure: structure)
        return (1...C.daysPerWeek).reduce(0.0) { total, day in
            let kind = cycleKind(structure[day] ?? .off, week: week)
            let meters: Double = switch kind {
            case .easy: floorKilometers((easySeconds ?? target.easyMaximumSeconds) / paces.easy * C.metersPerKilometer)
            case .optionalEasy: optionalLimit(paces: paces)
            case .long: week.longMeters
            case .threshold, .vo2max: qualityBudgetMeters(qualitySession(kind, week: week, weeks: [week], target: target, paces: paces, lowered: false))
            case .off, .race: 0
            }
            return total + meters
        }
    }
}
