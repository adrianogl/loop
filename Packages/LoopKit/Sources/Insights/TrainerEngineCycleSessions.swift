import Foundation
import Metrics
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    static func cycleQualitySession(_ kind: TrainerDayKind, week: TrainerWeek, weeks: [TrainerWeek], lowered: Bool) -> TrainerQualitySession {
        let slot = cycleSlot(of: week, in: weeks)
        if kind == .vo2max { return cycleVo2(week, slot: slot, lowered: lowered) }
        if isSpeedShortWeek(week) {
            return isCycleHillWeek(week, slot: slot) ? cycleHills(week, lowered: lowered) : cycleShortReps(week, position: slot % C.blockLength, lowered: lowered)
        }
        if !lowered, let session = cycleRacePace(week, slot: slot) { return session }
        let session = cycleThreshold(week, slot: slot, lowered: lowered)
        if week.cycle?.emphasis == .vo2, week.phase == .build, !week.isRecovery { return smallerThreshold(session) }
        return week.cycle?.emphasis == .threshold && !week.isRecovery && !lowered && week.phase != .specific ? longerBlocks(session) : session
    }

    static func isSpeedShortWeek(_ week: TrainerWeek) -> Bool {
        guard week.cycle?.focus == .speed, !week.isRecovery, let number = week.number else { return false }
        return !number.isMultiple(of: 2)
    }

    static func cycleQualityKind(_ kind: TrainerDayKind, week: TrainerWeek) -> TrainerDayKind {
        kind == .threshold && isSpeedShortWeek(week) ? .vo2max : kind
    }

    static func longerBlocks(_ session: TrainerQualitySession) -> TrainerQualitySession {
        guard session.method == .cruiseIntervals, let block = session.blocks.first else { return session }
        let total = session.blocks.reduce(0) { $0 + Double($1.repeats) * $1.meters }
        let options = C.cycleLongerBlockMeters.filter { $0 > block.meters }.map { size in
            TrainerQualityBlock(repeats: Int(total / size), meters: size)
        }.filter { $0.repeats > 1 }
        func meters(_ option: TrainerQualityBlock) -> Double { Double(option.repeats) * option.meters }
        let best = options.max { (meters($0), $1.meters) < (meters($1), $0.meters) }
        if let best, meters(best) == total || total > C.cycleTempoMaximumMeters {
            var longer = session
            longer.blocks = [best]
            return longer
        }
        return TrainerQualitySession(
            kind: .threshold, method: .tempo, blocks: [TrainerQualityBlock(repeats: 1, meters: min(floorKilometers(total), C.cycleTempoMaximumMeters))],
            closing: false, variant: .continuousTempo
        )
    }

    static func smallerThreshold(_ session: TrainerQualitySession) -> TrainerQualitySession {
        guard let block = session.blocks.first else { return session }
        let limit = max(Double(block.repeats) * block.meters * C.cycleThresholdSmallShare, C.cycleThresholdMinimumMeters)
        let options = Set([block.meters, C.thresholdFractionedMeters])
            .map { TrainerQualityBlock(repeats: min(Int(limit / $0), block.repeats), meters: $0) }
            .filter { $0.repeats > 1 && $0.meters <= block.meters }
        guard let best = options.max(by: { (Double($0.repeats) * $0.meters, $0.meters) < (Double($1.repeats) * $1.meters, $1.meters) }) else { return session }
        var smaller = session
        smaller.blocks = [best]
        return smaller
    }

    static func cycleThreshold(_ week: TrainerWeek, slot: Int, lowered: Bool) -> TrainerQualitySession {
        let work = min(max(week.skeletonMeters * C.cycleThresholdShare, C.cycleThresholdMinimumMeters), C.cycleThresholdMaximumMeters)
        func fitted(_ size: Double, _ meters: Double, minimum: Int = 1) -> TrainerQualityBlock {
            let wanted = max(Int((meters / size).rounded()), minimum)
            let repeats = min(wanted, Int(min(work + C.cycleThresholdSlackMeters, C.cycleThresholdMaximumMeters) / size))
            let isTooSmall = Double(repeats) * size < C.cycleThresholdMinimumMeters || repeats == 1 && wanted > 1
            if isTooSmall, size > C.thresholdFractionedMeters { return fitted(size - C.metersPerKilometer, meters, minimum: minimum) }
            return TrainerQualityBlock(repeats: max(repeats - (lowered ? 1 : 0), 1), meters: size)
        }
        func intervals(_ block: TrainerQualityBlock) -> TrainerQualitySession {
            TrainerQualitySession(kind: .threshold, method: .cruiseIntervals, blocks: [block], closing: false)
        }
        if week.isRecovery {
            let long = week.phase == .specific && week.skeletonMeters >= C.cycleStepSmallWeekMeters
            return intervals(TrainerQualityBlock(repeats: 2, meters: long ? 3_000 : 2_000))
        }
        let small = work * C.cycleThresholdSmallShare
        let focus = week.cycle?.focus
        if focus == .comeback { return intervals(fitted(2_000, work, minimum: 2)) }
        if focus == .maintenance || focus == .speed { return intervals(fitted(2_000, work, minimum: 2)) }
        switch (week.phase, slot % C.blockLength) {
        case (.specific, 0): return intervals(fitted(3_000, work))
        case (.specific, 2) where !lowered:
            let meters = max(min(floorKilometers(work), C.cycleTempoMaximumMeters), C.cycleThresholdMinimumMeters)
            return TrainerQualitySession(
                kind: .threshold, method: .tempo, blocks: [TrainerQualityBlock(repeats: 1, meters: meters)], closing: false, variant: .continuousTempo
            )
        case (.build, 1), (.specific, _): return intervals(fitted(3_000, work))
        case (.build, 2): return intervals(fitted(3_000, small))
        case (_, 1): return intervals(fitted(4_000, work))
        case (_, 2): return intervals(fitted(2_000, small, minimum: 2))
        default: return intervals(fitted(2_000, work, minimum: 2))
        }
    }

    static func cycleRacePace(_ week: TrainerWeek, slot: Int) -> TrainerQualitySession? {
        guard let cycle = week.cycle, cycle.focus == .performance, week.phase == .specific, !week.isRecovery, slot == C.cycleLongestSlot,
              let meters = cycle.referenceMeters, var block = C.cycleRacePaceBlocks[meters] else { return nil }
        let cap = week.skeletonMeters * C.cycleRacePaceWeekShare
        while block.repeats > 1, Double(block.repeats) * block.meters > cap { block.repeats -= 1 }
        if cycle.isMarathon { block.meters = min(block.meters, floorKilometers(cap)) }
        guard Double(block.repeats) * block.meters <= cap, block.meters >= C.cycleRacePaceMinimumMeters else { return nil }
        return TrainerQualitySession(kind: .threshold, method: .racePace, blocks: [block], closing: false, variant: .referencePace)
    }

    static func cycleVo2(_ week: TrainerWeek, slot: Int, lowered: Bool) -> TrainerQualitySession {
        let position = slot % C.blockLength
        if week.cycle?.focus != .speed, isCycleHillWeek(week, slot: slot) { return cycleHills(week, lowered: lowered) }
        if week.cycle?.focus == .performance, week.phase == .base { return cycleShortReps(week, position: position, lowered: lowered) }
        let isHarder = week.phase == .specific || week.cycle?.emphasis == .vo2 && week.phase == .build
        let blocks: [TrainerQualityBlock]
        if week.isRecovery {
            blocks = [week.phase == .specific ? C.cycleVo2SpecificLight : C.cycleVo2BuildLight]
        } else if lowered {
            blocks = [TrainerQualityBlock(repeats: C.vo2RecoveryRepeats, meters: C.vo2OneKmMeters)]
        } else {
            blocks = (isHarder ? C.cycleVo2Specific : C.cycleVo2Build)[position]
        }
        return cappedQuality(
            TrainerQualitySession(kind: .vo2max, method: .intervals, blocks: blocks, closing: true), weekMeters: week.skeletonMeters
        )
    }

    static func cycleHills(_ week: TrainerWeek, lowered: Bool) -> TrainerQualitySession {
        let cap = Int(week.skeletonMeters * C.cycleShortRepsWeekShare / C.hillMeters)
        let repeats = max(min(lowered ? C.hillRecoveryRepeats : C.hillRepeats, cap), C.cycleShortRepsMinimum)
        return TrainerQualitySession(
            kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: repeats, meters: C.hillMeters)], closing: false, variant: .hills
        )
    }

    static func cycleShortReps(_ week: TrainerWeek, position: Int, lowered: Bool) -> TrainerQualitySession {
        var block = week.isRecovery ? C.cycleShortRepsLight : C.cycleShortReps[position]
        let cap = Int(week.skeletonMeters * C.cycleShortRepsWeekShare / block.meters)
        block.repeats = max(min(block.repeats, cap) - (lowered ? 2 : 0), C.cycleShortRepsMinimum)
        return TrainerQualitySession(kind: .vo2max, method: .intervals, blocks: [block], closing: false, variant: .shortReps)
    }

    static func cycleTargetPace(week: TrainerWeek, paces: TrainerPaces) -> Double? {
        week.cycle?.referenceMeters.map { equivalentPace(threshold: paces.threshold, meters: $0) }
    }

    static func cycleMediumLongDay(week: TrainerWeek, structure: [Int: TrainerDayKind]) -> Int? {
        guard week.number != nil, let focus = week.cycle?.focus, C.cycleMediumLongFoci.contains(focus),
              week.targetMeters >= C.mediumLongWeekMeters, isProgressionWeek(week),
              let long = (1...C.daysPerWeek).first(where: { structure[$0] == .long }) else { return nil }
        let day = shifted(long, by: -C.cycleMediumLongBeforeLongDays)
        return structure[day] == .easy ? day : nil
    }
}
