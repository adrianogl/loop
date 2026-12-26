import Foundation
import GarminAPI
import Insights
import LoopCore

enum WeeklyEmailNextBuilder {
    private typealias C = WeeklyPublishConstants
    private typealias E = WeeklyEmailText

    static func runs(_ workouts: [TrainerWorkout], from start: Day, thresholdHeartRate: Int?, maxHeartRate: Int?) -> [WeeklyEmailRun] {
        let end = start.adding(days: C.lastDayOffset)
        let bands = TrainerZones.bands(thresholdHeartRate: thresholdHeartRate, paces: nil, maxHeartRate: maxHeartRate)
        return workouts
            .filter { $0.day >= start && $0.day <= end && !TrainerSendConstants.skippedKinds.contains($0.kind) }
            .sorted { $0.day < $1.day }
            .map { workout in
                let steps = TrainerSendBuilder.runSteps(workout, thresholdHeartRate: thresholdHeartRate, maxHeartRate: maxHeartRate)
                return WeeklyEmailRun(
                    day: workout.day.iso,
                    weekday: WeeklyEmailBuilder.clip(WeeklyPublishText.weekday(workout.day), C.weekdayLimit),
                    title: WeeklyEmailBuilder.clip(workout.title, C.runTitleLimit),
                    steps: limited(lines(steps, long: workout.kind == .long, bands: bands))
                )
            }
    }

    static func limited(_ steps: [WeeklyEmailStep]) -> [WeeklyEmailStep] {
        guard steps.count > C.stepsLimit else { return steps }
        return steps.prefix(C.stepsLimit - 1) + [WeeklyEmailStep(text: C.ellipsis, zone: nil)]
    }

    static func lines(_ steps: [PlannedRunStep], long: Bool, bands: [TrainerZoneBand]) -> [WeeklyEmailStep] {
        steps.flatMap { lines($0, single: steps.count == 1, long: long, bands: bands) }
    }

    private static func lines(_ step: PlannedRunStep, single: Bool, long: Bool, bands: [TrainerZoneBand]) -> [WeeklyEmailStep] {
        switch step {
        case let .warmup(meters, fastest, slowest, heartRate):
            return [line(
                "\(E.warmup) \(E.distance(meters))", pace: E.paceRange(fastest, slowest), time: time(meters, fastest, slowest, repeated: false),
                heartRate: heartRate, bands: bands
            )]
        case let .cooldown(meters, fastest, slowest, heartRate):
            return [line(
                "\(E.cooldown) \(E.distance(meters))", pace: E.paceRange(fastest, slowest) ?? E.free, time: time(meters, fastest, slowest, repeated: false),
                heartRate: heartRate, bands: bands
            )]
        case let .interval(meters, fastest, slowest, heartRate):
            let size = single ? "\(E.distance(meters)) \(E.continuous)" : E.distance(meters)
            return [line(size, pace: E.paceRange(fastest, slowest), time: time(meters, fastest, slowest, repeated: false), heartRate: heartRate, bands: bands)]
        case let .recovery(meters, fastest, slowest):
            return [line("\(E.trot) \(E.distance(meters))", pace: E.paceRange(fastest, slowest), heartRate: nil, bands: bands)]
        case let .rest(seconds):
            return [line(E.rest(seconds), pace: nil, heartRate: nil, bands: bands)]
        case let .repeated(times, inner):
            return inner.flatMap { step -> [WeeklyEmailStep] in
                switch step {
                case let .interval(meters, fastest, slowest, heartRate):
                    return [line(
                        E.repeated(times, meters), pace: E.paceRange(fastest, slowest), time: time(meters, fastest, slowest, repeated: times > 1),
                        heartRate: heartRate, bands: bands
                    )]
                case let .rest(seconds):
                    return [line(E.between(long: long, E.rest(seconds)), pace: nil, heartRate: nil, bands: bands)]
                case let .recovery(meters, fastest, slowest):
                    return [line(E.between(long: long, E.trotPause(meters)), pace: E.paceRange(fastest, slowest), heartRate: nil, bands: bands)]
                default:
                    return lines(step, single: false, long: long, bands: bands)
                }
            }
        }
    }

    private static func line(_ text: String, pace: String?, time: String? = nil, heartRate: ClosedRange<Int>?, bands: [TrainerZoneBand]) -> WeeklyEmailStep {
        WeeklyEmailStep(
            text: WeeklyEmailBuilder.clip(E.line([text, pace, time]), C.stepTextLimit),
            zone: heartRate.map { WeeklyEmailBuilder.clip(zone($0, bands: bands), C.zoneLimit) }
        )
    }

    private static func time(_ meters: Double, _ fastest: Double?, _ slowest: Double?, repeated: Bool) -> String? {
        RunTimeText.duration(meters: meters, paceLow: fastest, paceHigh: slowest, repeated: repeated)
    }

    static func zone(_ heartRate: ClosedRange<Int>, bands: [TrainerZoneBand]) -> String {
        let band = bands.first { $0.heartRateLow == heartRate.lowerBound && $0.heartRateHigh == heartRate.upperBound }
        return E.zone(band?.zone, low: heartRate.lowerBound, high: heartRate.upperBound)
    }

    static func mfitExercises(_ blocks: [StrengthBlock]) -> [String] {
        blocks.flatMap { block in block.exercises.map { E.mfitExercise($0, sets: block.sets) } }
    }

    static func trainerExercises(_ exercises: [GeneratedExercise]) -> [String] {
        exercises.map(E.trainerExercise)
    }

    static func sessions(_ sessions: [WeeklyNextSession]) -> [WeeklyEmailSession] {
        sessions.sorted { $0.day < $1.day }.prefix(C.sessionsLimit).map { session in
            WeeklyEmailSession(
                day: session.day.iso,
                weekday: WeeklyEmailBuilder.clip(WeeklyPublishText.weekday(session.day), C.weekdayLimit),
                title: WeeklyEmailBuilder.clip(session.title, C.strengthTitleLimit),
                source: TrainerStrengthText.sourceName(session.source),
                minutes: session.minutes.flatMap { $0 > 0 ? min($0, C.minutesLimit) : nil },
                exercises: session.exercises.prefix(C.exercisesLimit).map { WeeklyEmailBuilder.clip($0, C.exerciseLimit) }.filter { !$0.isEmpty }
            )
        }
    }

    static func restDays(from start: Day, runs: [WeeklyEmailRun], strength: [WeeklyEmailSession]) -> String? {
        let busy = Set(runs.map(\.day) + strength.map(\.day))
        let free = (0...C.lastDayOffset).map { start.adding(days: $0) }.filter { !busy.contains($0.iso) }
        return E.restDays(free).map { WeeklyEmailBuilder.clip($0, C.restDaysLimit) }
    }
}
