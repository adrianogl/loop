import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerDayReviewBuilder {
    private typealias C = TrainerDayReviewConstants
    private typealias P = PlanDoneConstants
    private typealias T = PlanDoneText

    static func table(_ workout: TrainerWorkout, run: TrainerRun, forecast: PlannedForecast, timerSeconds: Double?) -> PlanDoneTable {
        let facts = facts(run, timerSeconds: timerSeconds)
        let isSeries = workout.steps.filter(\.isMainWork).reduce(0) { $0 + $1.repeats } > 1
        return PlanDoneTable(rows: [
            distance(workout, run: run), PlanDoneBuilder.time(forecast, done: facts), pace(workout, check: facts.check, isSeries: isSeries),
            PlanDoneBuilder.heartRate(forecast, done: facts, isSeries: isSeries),
        ].compactMap { $0 })
    }

    private static func facts(_ run: TrainerRun, timerSeconds: Double?) -> PlanDoneFacts {
        let kilometers = run.meters / WorkoutConstants.metersPerKilometer
        let average = kilometers > 0 && run.seconds > 0 ? run.seconds / kilometers : nil
        return PlanDoneFacts(
            check: CompletedCheck(
                kilometers: kilometers, paceSecondsPerKm: run.blocksPaceSeconds ?? average, averageHeartRate: run.blocksHeartRate ?? run.averageHeartRate,
                fadeSecondsPerKm: nil, isBlocks: run.blocksPaceSeconds != nil
            ),
            movingSeconds: run.seconds > 0 ? run.seconds : nil, timerSeconds: timerSeconds, blocks: [], effect: nil
        )
    }

    private static func distance(_ workout: TrainerWorkout, run: TrainerRun) -> PlanDoneRow? {
        guard run.meters > 0 else { return nil }
        let planned = TrainerText.distance(workout.totalMeters)
        let done = TrainerText.distance(run.meters)
        let gap = run.meters - workout.totalMeters
        let word = planned == done ? P.equal : String(format: gap > 0 ? P.aboveFormat : P.belowFormat, TrainerText.distance(abs(gap)))
        return PlanDoneRow(kind: .distance, title: C.distance, planned: planned, done: done, word: word)
    }

    private static func pace(_ workout: TrainerWorkout, check: CompletedCheck, isSeries: Bool) -> PlanDoneRow? {
        guard let done = check.paceSecondsPerKm.map({ Int($0.rounded()) }) else { return nil }
        let planned = plannedPace(workout, isBlocks: check.isBlocks)
        return PlanDoneRow(
            kind: .pace, title: !check.isBlocks ? C.pace : isSeries ? C.paceRepeats : C.paceBlock,
            planned: planned.map { "\(WorkoutFormat.clock(Double($0.lowerBound)))\(P.rangeSeparator)\(WorkoutFormat.clock(Double($0.upperBound)))" },
            done: WorkoutFormat.clock(Double(done)), word: planned.map { paceWord($0, done: done) }
        )
    }

    private static func paceWord(_ range: ClosedRange<Int>, done: Int) -> String {
        if range.contains(done) { return P.inside }
        return T.pace(done - (done < range.lowerBound ? range.lowerBound : range.upperBound))
    }

    static func plannedPace(_ workout: TrainerWorkout, isBlocks: Bool) -> ClosedRange<Int>? {
        let steps = workout.steps.filter { isBlocks ? $0.isMainWork : !$0.isStrides && $0.meters > 0 }
        let bands = steps.map { step -> ClosedRange<Int>? in
            guard let low = step.paceLow, let high = step.paceHigh, low <= high else { return nil }
            return Int(low.rounded())...Int(high.rounded())
        }
        guard let first = bands.first, bands.allSatisfy({ $0 == first }) else { return nil }
        return first
    }
}
