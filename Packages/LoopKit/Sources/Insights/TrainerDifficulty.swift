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

    public static func score(_ load: Double, reference: Double) -> Int {
        guard reference > 0 else { return C.lowestScore }
        let value = Int((load / reference * C.scale).rounded())
        return min(max(value, C.lowestScore), C.highestScore)
    }

    public static func band(_ score: Int) -> TrainerDifficultyBand {
        switch score {
        case ...C.lightMax: .light
        case ...C.moderateMax: .moderate
        case ...C.hardMax: .hard
        default: .veryHard
        }
    }

    public static func references(history: TrainerHistory, today: Day, weekStart: Day) -> TrainerDifficultyReferences {
        let since = today.adding(days: -C.runWindowDays)
        let runLoads = history.runs.filter { $0.day > since && $0.day <= today }.compactMap(doneLoad).map(\.value)
        let run = runLoads.count >= C.minimumRuns ? percentile(runLoads, C.referencePercentile) : nil
        let weeks = closedWeekLoads(history: history, weekStart: weekStart)
        let week = run != nil && weeks.count >= C.minimumWeeks ? percentile(weeks, C.referencePercentile) : nil
        let average = week.map { reference in
            let recent = weeks.prefix(C.averageWeeks).map { Double(score($0, reference: reference)) }
            return Int((recent.reduce(0, +) / Double(recent.count)).rounded())
        }
        return TrainerDifficultyReferences(run: run, week: week, weekAverage: average, runsWithHeartRate: runLoads.count)
    }

    public static func workout(
        _ workout: TrainerWorkout, run: TrainerRun?, planWorkouts: [TrainerWorkout], references: TrainerDifficultyReferences, fallback: PaceBand?
    ) -> TrainerWorkoutDifficulty? {
        guard let planned = plannedLoad(workout, fallback: fallback) else { return nil }
        let reference = references.run
        let plannedScore = reference.map { score(planned.value, reference: $0) }
        let done = run.flatMap(doneLoad)
        let doneScore = done.flatMap { load in reference.map { score(load.value, reference: $0) } }
        var result = TrainerWorkoutDifficulty(planned: planned, plannedScore: plannedScore, ran: run != nil, done: done, doneScore: doneScore)
        if let plannedScore, let reference {
            let others = planWorkouts.filter { $0.day != workout.day && counts($0.kind) }.compactMap { other in
                plannedLoad(other, fallback: fallback).map { (workout: other, load: $0.value, score: score($0.value, reference: reference)) }
            }
            result.lighter = others.filter { $0.score < plannedScore }.max { $0.load < $1.load }
                .map { TrainerDifficultyComparison(workout: $0.workout, score: $0.score) }
            result.heavier = others.filter { $0.score > plannedScore }.min { $0.load < $1.load }
                .map { TrainerDifficultyComparison(workout: $0.workout, score: $0.score) }
        }
        if let plannedScore, let doneScore, let done, abs(doneScore - plannedScore) >= C.reasonGap {
            result.reason = reason(planned: planned, done: done)
        }
        return result
    }

    public static func week(
        start: Day, workouts: [TrainerWorkout], matchedRuns: [Day: TrainerRun], history: TrainerHistory, today: Day,
        references: TrainerDifficultyReferences, fallback: PaceBand?
    ) -> TrainerWeekDifficulty? {
        let hostDays = Set(matchedRuns.filter { $0.key != $0.value.day }.map(\.value.day))
        var cost = 0.0
        var planned = 0.0
        var days: [TrainerWeekDifficultyDay] = []
        for offset in 0..<C.daysPerWeek {
            let day = start.adding(days: offset)
            let workout = workouts.first { $0.day == day && $0.kind != .off }
            let plannedDay = workout.flatMap { plannedLoad($0, fallback: fallback) }?.value
            let counted = workout.map { counts($0.kind) } ?? false
            if counted { planned += plannedDay ?? 0 }
            let state: TrainerWeekDayState
            var load: Double?
            if let run = matchedRuns[day] {
                state = .done
                load = doneLoad(run)?.value ?? plannedDay
            } else if hostDays.contains(day) {
                state = .rest
            } else if day <= today, let run = TrainerEngine.dayRun(history.runs, on: day) {
                state = .done
                load = doneLoad(run)?.value ?? plannedDay
            } else if counted, day >= today {
                state = .upcoming
                load = plannedDay
            } else {
                state = counted ? .missed : .rest
            }
            cost += load ?? 0
            days.append(TrainerWeekDifficultyDay(
                day: day, state: state, kind: workout?.kind,
                score: load.flatMap { value in references.run.map { score(value, reference: $0) } },
                plannedScore: counted ? plannedDay.flatMap { value in references.run.map { score(value, reference: $0) } } : nil,
                isToday: day == today
            ))
        }
        guard cost > 0 || planned > 0 else { return nil }
        return TrainerWeekDifficulty(
            score: references.week.map { score(cost, reference: $0) },
            plannedScore: planned > 0 ? references.week.map { score(planned, reference: $0) } : nil,
            average: references.weekAverage,
            days: days
        )
    }

    static func weighted(_ minutes: [Double]) -> Double {
        zip(minutes, C.zoneWeights).reduce(0) { $0 + $1.0 * $1.1 }
    }

    static func percentile(_ values: [Double], _ fraction: Double) -> Double? {
        let sorted = values.sorted()
        guard let first = sorted.first else { return nil }
        guard sorted.count > 1 else { return first }
        let rank = fraction * Double(sorted.count - 1)
        let lower = Int(rank.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        return sorted[lower] + (sorted[upper] - sorted[lower]) * (rank - Double(lower))
    }

    private static func closedWeekLoads(history: TrainerHistory, weekStart: Day) -> [Double] {
        (1...C.referenceWeeks).compactMap { back in
            let start = weekStart.adding(days: -back * C.daysPerWeek)
            let end = start.adding(days: C.daysPerWeek)
            let loads = history.runs.filter { $0.day >= start && $0.day < end }.compactMap(doneLoad)
            return loads.isEmpty ? nil : loads.reduce(0) { $0 + $1.value }
        }
    }

    private static func counts(_ kind: TrainerDayKind) -> Bool {
        kind != .off && kind != .optionalEasy
    }

    private static func reason(planned: TrainerLoad, done: TrainerLoad) -> TrainerDifficultyReason? {
        let zones = 1...C.zoneWeights.count
        guard let zone = zones.max(by: { abs(done.minutes(in: $0) - planned.minutes(in: $0)) < abs(done.minutes(in: $1) - planned.minutes(in: $1)) })
        else { return nil }
        return TrainerDifficultyReason(zone: zone, doneMinutes: Int(done.minutes(in: zone).rounded()), plannedMinutes: Int(planned.minutes(in: zone).rounded()))
    }
}
