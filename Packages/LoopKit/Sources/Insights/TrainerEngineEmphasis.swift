import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    static func followingEmphasis(_ emphasis: TrainerEmphasis) -> TrainerEmphasis {
        let all = TrainerEmphasis.allCases
        return all[((all.firstIndex(of: emphasis) ?? 0) + 1) % all.count]
    }

    public static func currentEmphasis(_ plan: TrainerPlan) -> TrainerEmphasis {
        if let emphasis = plan.cycle?.emphasis { return emphasis }
        let done = plan.cycleRecords.filter { $0.focus == .performance }.count
        return TrainerEmphasis.allCases[done % TrainerEmphasis.allCases.count]
    }

    static func nextEmphasis(_ plan: TrainerPlan, review: TrainerCycleReview, history: TrainerHistory, today: Day) -> TrainerEmphasisChoice {
        let last = min(today, review.last)
        if review.doneShare < C.cycleIncreaseShare || !didEnoughRuns(plan, history: history, first: review.first, last: last) {
            return TrainerEmphasisChoice(emphasis: .long, cause: .regularity)
        }
        let current = currentEmphasis(plan)
        let progress = TrainerEmphasis.allCases.filter { $0 != current }.map { emphasis in
            (emphasis, emphasisProgress(emphasis, plan: plan, history: history, first: review.first, last: last))
        }
        let known = progress.compactMap { emphasis, value in value.map { (emphasis, $0) } }
        guard known.count == progress.count, let least = known.min(by: { $0.1 < $1.1 }) else {
            return TrainerEmphasisChoice(emphasis: followingEmphasis(current), cause: .rotation)
        }
        return TrainerEmphasisChoice(emphasis: least.0, cause: .leastProgress)
    }

    static func emphasisProgress(_ emphasis: TrainerEmphasis, plan: TrainerPlan, history: TrainerHistory, first: Day, last: Day) -> Double? {
        let kind: TrainerDayKind = switch emphasis {
        case .long: .long
        case .threshold: .threshold
        case .vo2: .vo2max
        }
        let costs = plan.workouts
            .filter { workout in
                workout.kind == kind && workout.day >= first && workout.day <= last && !(workout.variant.map(C.emphasisIgnoredVariants.contains) ?? false)
            }
            .sorted { $0.day < $1.day }
            .compactMap { workout -> Double? in
                guard let run = status(of: workout, history: history, today: last, plan: plan).run else { return nil }
                if emphasis != .long { return run.blocksPaceSeconds.flatMap { pace in run.blocksHeartRate.map { pace * $0 } } }
                guard run.meters > 0 else { return nil }
                return run.averageHeartRate.map { $0 * run.seconds / run.meters }
            }
        guard costs.count >= 2 * C.emphasisSessions else { return nil }
        func mean(_ values: ArraySlice<Double>) -> Double { values.reduce(0, +) / Double(values.count) }
        let before = mean(costs.prefix(C.emphasisSessions))
        return before > 0 ? (before - mean(costs.suffix(C.emphasisSessions))) / before : nil
    }
}
