import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    static func isCycleHillWeek(_ week: TrainerWeek, slot: Int) -> Bool {
        guard week.hills, !week.isRecovery, let cycle = week.cycle, let number = week.number else { return false }
        switch cycle.focus {
        case .performance: return week.phase == .base && (slot % C.blockLength).isMultiple(of: C.hillEvery)
        case .maintenance: return number % C.cycleMaintenanceHillEvery == C.hillEvery
        case .speed: return week.phase == .base && slot == 0
        case .volume, .endurance, .comeback: return false
        }
    }

    static func isHillRunWeek(_ week: TrainerWeek, weeks: [TrainerWeek]) -> Bool {
        guard week.hills, !week.isRecovery, !week.calm, let cycle = week.cycle, let number = week.number else { return false }
        switch cycle.focus {
        case .volume, .endurance:
            return week.phase == .base && (cycleSlot(of: week, in: weeks) % C.blockLength).isMultiple(of: C.hillEvery)
        case .comeback:
            let half = cycle.weeks / 2
            return number > half && !(number - half).isMultiple(of: C.hillEvery)
        case .performance, .speed, .maintenance:
            return false
        }
    }

    static func hillRunDay(week: TrainerWeek, weeks: [TrainerWeek], structure: [Int: TrainerDayKind], mediumLongDay: Int?) -> Int? {
        guard isHillRunWeek(week, weeks: weeks) else { return nil }
        let days = (1...C.daysPerWeek).filter { structure[$0] == .easy && $0 != mediumLongDay }
        let threshold = (1...C.daysPerWeek).first { structure[$0] == .threshold }
        let rested = days.first { day in
            guard let threshold else { return false }
            return day >= threshold + C.hillRunGapDays && structure[shifted(day, by: 1)] != .long
        }
        return rested ?? days.first
    }

    public static func lastDescent(of workout: TrainerWorkout) -> TrainerStep? {
        guard workout.variant == .hills || workout.variant == .hillSprints,
              let index = workout.steps.lastIndex(where: { $0.kind == .work && $0.method != .repetition && !$0.isStrides }),
              index + 1 < workout.steps.count else { return nil }
        let descent = workout.steps[index + 1]
        guard descent.kind == .recovery, descent.meters > 0, descent.restSeconds == nil else { return nil }
        var single = descent
        single.repeats = 1
        return single
    }

    static func hillRunWorkout(day: Day, meters: Double, paces: TrainerPaces, rationale: String) -> TrainerWorkout {
        let easy = band(paces.easy, C.easyBand)
        let hills = Double(2 * C.hillSprintRepeats) * C.hillSprintMeters
        let steps = [
            TrainerStep(kind: .steady, meters: meters - hills, paceLow: easy.low, paceHigh: easy.high),
            TrainerStep(kind: .work, repeats: C.hillSprintRepeats, meters: C.hillSprintMeters),
            TrainerStep(kind: .recovery, repeats: C.hillSprintRepeats - 1, meters: C.hillSprintMeters),
        ]
        return TrainerWorkout(
            day: day, kind: .easy, title: T.title(kind: .easy, meters: meters, variant: .hillSprints), totalMeters: meters, steps: steps,
            paceLow: easy.low, paceHigh: easy.high, rationale: "\(rationale) \(T.hillRunReason)", variant: .hillSprints
        )
    }
}
