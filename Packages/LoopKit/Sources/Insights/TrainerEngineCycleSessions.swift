import Foundation
import Metrics
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    static func cycleQualitySession(_ kind: TrainerDayKind, week: TrainerWeek, weeks: [TrainerWeek], lowered: Bool) -> TrainerQualitySession {
        let slot = cycleSlot(of: week, in: weeks)
        if kind == .vo2max { return cycleVo2(week, slot: slot, lowered: lowered) }
        if !lowered, let session = cycleRacePace(week, slot: slot) { return session }
        return cycleThreshold(week, slot: slot, lowered: lowered)
    }

    static func cycleThreshold(_ week: TrainerWeek, slot: Int, lowered: Bool) -> TrainerQualitySession {
        let work = min(max(week.skeletonMeters * C.cycleThresholdShare, C.cycleThresholdMinimumMeters), C.cycleThresholdMaximumMeters)
        func fitted(_ size: Double, _ meters: Double, minimum: Int = 1) -> TrainerQualityBlock {
            let most = max(minimum, Int(C.cycleThresholdMaximumMeters / size))
            let repeats = min(max(Int((meters / size).rounded()), minimum), most) - (lowered ? 1 : 0)
            return TrainerQualityBlock(repeats: max(repeats, 1), meters: size)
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
        if focus == .maintenance { return intervals(fitted(2_000, work, minimum: 2)) }
        switch (week.phase, slot % C.blockLength) {
        case (.specific, 0): return intervals(fitted(3_000, work))
        case (.specific, 2) where !lowered:
            let meters = max(min(floorKilometers(work), 8_000), C.cycleThresholdMinimumMeters)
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
        guard Double(block.repeats) * block.meters <= cap else { return nil }
        return TrainerQualitySession(kind: .threshold, method: .racePace, blocks: [block], closing: false, variant: .referencePace)
    }

    static func cycleVo2(_ week: TrainerWeek, slot: Int, lowered: Bool) -> TrainerQualitySession {
        let position = slot % C.blockLength
        if isCycleHillWeek(week, slot: slot) {
            let cap = Int(week.skeletonMeters * C.cycleShortRepsWeekShare / C.hillMeters)
            let repeats = max(min(lowered ? C.hillRecoveryRepeats : C.hillRepeats, cap), C.cycleShortRepsMinimum)
            return TrainerQualitySession(
                kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: repeats, meters: C.hillMeters)], closing: false, variant: .hills
            )
        }
        if week.cycle?.focus == .performance, week.phase == .base {
            var block = week.isRecovery ? C.cycleShortRepsLight : C.cycleShortReps[position]
            let cap = Int(week.skeletonMeters * C.cycleShortRepsWeekShare / block.meters)
            block.repeats = max(min(block.repeats, cap) - (lowered ? 2 : 0), C.cycleShortRepsMinimum)
            return TrainerQualitySession(kind: .vo2max, method: .intervals, blocks: [block], closing: false, variant: .shortReps)
        }
        let blocks: [TrainerQualityBlock]
        if week.isRecovery {
            blocks = [week.phase == .specific ? C.cycleVo2SpecificLight : C.cycleVo2BuildLight]
        } else if lowered {
            blocks = [TrainerQualityBlock(repeats: C.vo2RecoveryRepeats, meters: C.vo2OneKmMeters)]
        } else {
            blocks = (week.phase == .specific ? C.cycleVo2Specific : C.cycleVo2Build)[position]
        }
        return cappedQuality(
            TrainerQualitySession(kind: .vo2max, method: .intervals, blocks: blocks, closing: true), weekMeters: week.skeletonMeters
        )
    }

    static func cycleFinish(_ week: TrainerWeek, weeks: [TrainerWeek]) -> Double? {
        guard week.cycle?.focus == .performance, week.number != nil, !week.isRecovery, !week.calm,
              cycleSlot(of: week, in: weeks) == C.cycleFinishSlot else { return nil }
        let block = cycleBlock(of: week, in: weeks)
        let wished = C.cycleFinishMeters[min(block, C.cycleFinishMeters.count - 1)]
        return min(wished, floorKilometers(week.longMeters * C.cycleFinishLongShare))
    }

    static func cycleTargetPace(week: TrainerWeek, paces: TrainerPaces) -> Double? {
        week.cycle?.referenceMeters.map { equivalentPace(threshold: paces.threshold, meters: $0) }
    }

    static func cycleMediumLongDay(week: TrainerWeek, structure: [Int: TrainerDayKind]) -> Int? {
        guard week.number != nil, week.cycle?.focus == .performance || week.cycle?.focus == .volume,
              week.targetMeters >= C.mediumLongWeekMeters, isProgressionWeek(week),
              let long = (1...C.daysPerWeek).first(where: { structure[$0] == .long }) else { return nil }
        let day = shifted(long, by: -C.cycleMediumLongBeforeLongDays)
        return structure[day] == .easy ? day : nil
    }
}
