import Foundation
import LoopCore

private typealias C = TrainerDifficultyConstants

public enum TrainerDifficulty {
    public static func plannedLoad(_ workout: TrainerWorkout, fallback: PaceBand?) -> TrainerLoad? {
        guard workout.kind != .off, workout.totalMeters > 0 else { return nil }
        var minutes = Array(repeating: 0.0, count: C.zoneWeights.count)
        for timed in TrainerEngine.timedParts(workout, fallback: fallback) {
            let seconds: Double
            switch timed.part {
            case .fixed(let value):
                seconds = max(value, 0)
            case .distance(let meters, _):
                guard meters > 0 else { continue }
                guard let range = RunTimeEstimate.total([timed.part], fallback: fallback) else { return nil }
                seconds = (range.fastest + range.slowest) / 2
            case .open:
                continue
            }
            let zone = min(max(timed.zone ?? C.untargetedZone, 1), minutes.count)
            minutes[zone - 1] += seconds / C.secondsPerMinute
        }
        return TrainerLoad(zoneMinutes: minutes)
    }

    public static func doneLoad(_ run: TrainerRun) -> TrainerLoad? {
        guard let seconds = run.zoneSeconds, seconds.contains(where: { $0 > 0 }) else { return nil }
        return TrainerLoad(zoneMinutes: C.zoneWeights.indices.map { seconds.indices.contains($0) ? seconds[$0] / C.secondsPerMinute : 0 })
    }

    public static func intensity(_ load: TrainerLoad) -> TrainerIntensity {
        let total = load.totalMinutes
        guard total > 0 else { return .light }
        if load.minutes(from: C.hardFromZone) / total >= C.intensityShare { return .hard }
        if load.minutes(from: C.moderateFromZone) / total >= C.intensityShare { return .moderate }
        return .light
    }

    public static func workoutScore(_ load: Double) -> Int {
        score(load, scale: C.workoutScale)
    }

    public static func weekScore(_ load: Double) -> Int {
        score(load, scale: C.weekScale)
    }

    public static func weekAverage(history: TrainerHistory, weekStart: Day) -> Int? {
        let loads = (1...C.averageWeeks).compactMap { back -> Double? in
            let start = weekStart.adding(days: -back * C.daysPerWeek)
            let end = start.adding(days: C.daysPerWeek)
            let runs = history.runs.filter { $0.day >= start && $0.day < end }.compactMap(doneLoad)
            return runs.isEmpty ? nil : runs.reduce(0) { $0 + $1.value }
        }
        guard loads.count >= C.minimumAverageWeeks else { return nil }
        let scores = loads.map { Double(weekScore($0)) }
        return Int((scores.reduce(0, +) / Double(scores.count)).rounded())
    }

    public static func workout(
        _ workout: TrainerWorkout, run: TrainerRun?, planWorkouts: [TrainerWorkout], fallback: PaceBand?
    ) -> TrainerWorkoutDifficulty? {
        guard let planned = plannedLoad(workout, fallback: fallback) else { return nil }
        let plannedScore = workoutScore(planned.value)
        let done = run.flatMap(doneLoad)
        let doneScore = done.map { workoutScore($0.value) }
        var result = TrainerWorkoutDifficulty(planned: planned, plannedScore: plannedScore, ran: run != nil, done: done, doneScore: doneScore)
        let others = planWorkouts.filter { $0.day != workout.day && counts($0.kind) }.compactMap { other in
            plannedLoad(other, fallback: fallback).map { (workout: other, load: $0) }
        }
        let week = workout.day.weekStart
        let sameWeek = others.filter { $0.workout.day.weekStart == week }
        result.longestOfWeek = counts(workout.kind) && !sameWeek.isEmpty && sameWeek.allSatisfy { $0.load.totalMinutes < planned.totalMinutes }
        result.lighter = closest(others.filter { workoutScore($0.load.value) < plannedScore }, to: workout.day, preferHighest: true)
        result.heavier = closest(others.filter { workoutScore($0.load.value) > plannedScore }, to: workout.day, preferHighest: false)
        if let done, let doneScore, done.intensity != planned.intensity || abs(doneScore - plannedScore) >= C.reasonGap {
            result.reason = reason(planned: planned, done: done, intensityChanged: done.intensity != planned.intensity)
        }
        return result
    }

    public static func week(
        start: Day, workouts: [TrainerWorkout], matchedRuns: [Day: TrainerRun], history: TrainerHistory, today: Day, average: Int?, fallback: PaceBand?
    ) -> TrainerWeekDifficulty? {
        let hostDays = Set(matchedRuns.filter { $0.key != $0.value.day }.map(\.value.day))
        var cost = 0.0
        var planned = 0.0
        var days: [TrainerWeekDifficultyDay] = []
        for offset in 0..<C.daysPerWeek {
            let day = start.adding(days: offset)
            let workout = workouts.first { $0.day == day && $0.kind != .off }
            let plannedDay = workout.flatMap { plannedLoad($0, fallback: fallback) }
            let counted = workout.map { counts($0.kind) } ?? false
            if counted { planned += plannedDay?.value ?? 0 }
            let state: TrainerWeekDayState
            var load: TrainerLoad?
            var done: TrainerLoad?
            if let run = matchedRuns[day] {
                state = .done
                done = doneLoad(run)
                load = done ?? plannedDay
            } else if hostDays.contains(day) {
                state = .rest
            } else if day <= today, let run = TrainerEngine.dayRun(history.runs, on: day) {
                state = .done
                done = doneLoad(run)
                load = done ?? plannedDay
            } else if counted, day >= today {
                state = .upcoming
                load = plannedDay
            } else {
                state = counted ? .missed : .rest
            }
            cost += load?.value ?? 0
            days.append(TrainerWeekDifficultyDay(
                day: day, state: state, kind: workout?.kind, score: load.map { workoutScore($0.value) }, intensity: load?.intensity, plannedIntensity: plannedDay?.intensity, isToday: day == today,
                plannedScore: plannedDay.map { workoutScore($0.value) }, doneScore: done.map { workoutScore($0.value) },
                name: workout?.name
            ))
        }
        guard cost > 0 || planned > 0 else { return nil }
        return TrainerWeekDifficulty(score: weekScore(cost), plannedScore: planned > 0 ? weekScore(planned) : nil, average: average, days: days)
    }

    static func weighted(_ minutes: [Double]) -> Double {
        zip(minutes, C.zoneWeights).reduce(0) { $0 + $1.0 * $1.1 }
    }

    private static func score(_ load: Double, scale: Double) -> Int {
        min(max(Int((load / scale).rounded()), C.lowestScore), C.highestScore)
    }

    private static func closest(_ candidates: [(workout: TrainerWorkout, load: TrainerLoad)], to day: Day, preferHighest: Bool) -> TrainerDifficultyComparison? {
        let best = candidates.min { lhs, rhs in
            let left = workoutScore(lhs.load.value), right = workoutScore(rhs.load.value)
            if left != right { return preferHighest ? left > right : left < right }
            return abs(lhs.workout.day.days(until: day)) < abs(rhs.workout.day.days(until: day))
        }
        return best.map { TrainerDifficultyComparison(workout: $0.workout, score: workoutScore($0.load.value)) }
    }

    private static func counts(_ kind: TrainerDayKind) -> Bool {
        kind != .off && kind != .optionalEasy
    }

    private static func reason(planned: TrainerLoad, done: TrainerLoad, intensityChanged: Bool) -> TrainerDifficultyReason? {
        let zones = intensityChanged ? C.moderateFromZone...C.zoneWeights.count : 1...C.zoneWeights.count
        guard let zone = zones.max(by: { abs(done.minutes(in: $0) - planned.minutes(in: $0)) < abs(done.minutes(in: $1) - planned.minutes(in: $1)) })
        else { return nil }
        return TrainerDifficultyReason(zone: zone, doneMinutes: Int(done.minutes(in: zone).rounded()), plannedMinutes: Int(planned.minutes(in: zone).rounded()))
    }
}
