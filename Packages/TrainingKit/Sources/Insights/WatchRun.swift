import Foundation
import GarminAPI
import TrainingCore
import WorkoutAnalysis

private typealias C = WatchRunConstants

public enum WatchRun {
    public static func plan(_ input: WatchRunInput) -> WatchRunPlan? {
        let flat = input.steps.flatMap { flatten($0, rep: 0, reps: 0, strides: false) }
        guard !flat.isEmpty, flat.count <= C.maximumSteps else { return nil }
        var steps: [WatchRunStep] = []
        var bases: [(slow: Double, fast: Double)?] = []
        var position = 0.0
        let spans = input.workout.map(zoneSpans) ?? []
        for item in flat {
            guard let built = step(item, intervals: input.intervals) else { return nil }
            let target = courseTarget(at: position, meters: item.step.meters, in: input.course)
            var result = built
            result.terrain = target.map { terrain($0.terrain) } ?? .none
            result.zone = zone(item.step, at: position, in: spans)
            steps.append(result)
            bases.append(band(item.step).map { ($0.slow - (target?.paceShift ?? 0), $0.fast - (target?.paceShift ?? 0)) })
            position += item.step.meters ?? 0
        }
        let restFlags = flat.map { $0.step.kind == .rest }
        let estimates = steps.indices.map { estimatedMeters(steps[$0], rest: restFlags[$0]) }
        let ring = input.intervals
            ? intervalRing(&steps, estimates: estimates)
            : stageRing(&steps, estimates: estimates, bases: bases, strides: flat.map(\.strides), rests: restFlags)
        guard ring.count <= C.maximumRing else { return nil }
        let total = Int(estimates.reduce(0, +).rounded())
        return WatchRunPlan(
            version: C.version, day: input.day.iso, label: label(workout: input.workout, title: input.title), total: total, steps: steps, ring: ring,
            heat: heatTable(steps: steps, input: input)
        )
    }

    public static func isIntervals(workout: TrainerWorkout?, steps: [PlannedStep]) -> Bool {
        if let workout {
            return workout.kind == .vo2max || workout.steps.contains { $0.kind == .work && $0.method == .intervals }
        }
        return steps.contains { step in
            step.repeats > 1 && !step.isStrides && step.children.contains { $0.kind == .active }
                && step.children.contains { $0.kind == .recovery || $0.kind == .rest }
        }
    }

    public static func heatBasis(entries: DayAdjustEntries?, heatShare: Double?, hour: Int) -> WatchRunHeatBasis {
        guard let entries else { return WatchRunHeatBasis(hour: hour) }
        let factors = DayAdjust.factors(
            score: entries.score, temperature: entries.temperature, dewPoint: entries.dewPoint, radiation: entries.radiation,
            hotSessions: entries.hotSessions, heavyLegs: entries.heavyLegs
        )
        return WatchRunHeatBasis(
            hour: entries.hour, appliedShare: heatShare ?? 0, fixedSeconds: factors?.fixedSeconds ?? 0, hotSessions: entries.hotSessions
        )
    }

    public static func label(workout: TrainerWorkout?, title: String) -> String {
        if let workout { return label(workout) }
        let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR")).lowercased()
        return C.titleLabels.first { entry in entry.keys.contains { folded.contains($0) } }?.label ?? C.defaultLabel
    }

    private static func label(_ workout: TrainerWorkout) -> String {
        let methods = Set(workout.steps.compactMap(\.method) + [workout.method].compactMap { $0 })
        switch workout.kind {
        case .long: return workout.variant == .progressiveLong ? C.progressiveLabel : C.longLabel
        case .easy: return C.easyLabel
        case .optionalEasy: return C.recoveryLabel
        case .threshold:
            if methods.contains(.racePace) { return C.paceLabel }
            return workout.variant == .progressiveThreshold ? C.progressiveLabel : C.thresholdLabel
        case .vo2max: return methods.contains(.goalPace) ? C.paceLabel : C.vo2Label
        case .race, .off: return C.defaultLabel
        }
    }

    static func zoneSpans(_ workout: TrainerWorkout) -> [WatchRunZoneSpan] {
        var spans: [WatchRunZoneSpan] = []
        var position = 0.0
        func add(_ step: TrainerStep) {
            let meters = step.kind == .recovery && (step.restSeconds ?? 0) > 0 ? 0 : step.meters
            guard meters > 0 else { return }
            spans.append(WatchRunZoneSpan(start: position, end: position + meters, kind: step.kind, zone: TrainerZones.zone(step, in: workout)))
            position += meters
        }
        let steps = workout.steps
        var index = 0
        while index < steps.count {
            let step = steps[index]
            let next = index + 1 < steps.count ? steps[index + 1] : nil
            if step.kind != .recovery, step.repeats > 1, let next, next.kind == .recovery,
               next.repeats == step.repeats || next.repeats == step.repeats - 1 {
                for repetition in 0..<step.repeats {
                    add(step)
                    if repetition < next.repeats { add(next) }
                }
                index += 2
                continue
            }
            for _ in 0..<max(step.repeats, 1) { add(step) }
            index += 1
        }
        return spans
    }

    private static func zone(_ step: PlannedStep, at position: Double, in spans: [WatchRunZoneSpan]) -> Int {
        guard let meters = step.meters, meters > 0 else { return 0 }
        let middle = position + meters / 2
        guard let span = spans.first(where: { $0.start <= middle && middle < $0.end }), matches(step.kind, span.kind),
              let zone = span.zone, C.zoneRange.contains(zone) else { return 0 }
        return zone
    }

    private static func matches(_ planned: PlannedStepKind, _ trainer: TrainerStepKind) -> Bool {
        switch planned {
        case .warmup: trainer == .warmup
        case .cooldown: trainer == .cooldown
        case .recovery, .rest: trainer == .recovery
        case .active, .other: trainer == .work || trainer == .steady
        }
    }

    static func flatten(_ step: PlannedStep, rep: Int, reps: Int, strides: Bool) -> [WatchRunFlatStep] {
        guard !step.children.isEmpty else { return [WatchRunFlatStep(step: step, rep: rep, reps: reps, strides: strides)] }
        let count = max(step.repeats, 1)
        return (1...count).flatMap { iteration in
            step.children.flatMap { child in
                count > 1
                    ? flatten(child, rep: iteration, reps: count, strides: step.isStrides)
                    : flatten(child, rep: rep, reps: reps, strides: strides)
            }
        }
    }

    private static func step(_ item: WatchRunFlatStep, intervals: Bool) -> WatchRunStep? {
        let planned = item.step
        let kind = kind(planned.kind, strides: item.strides, intervals: intervals)
        let meters = Int((planned.meters ?? 0).rounded())
        let seconds = planned.meters == nil ? Int((planned.seconds ?? 0).rounded()) : 0
        guard (0...C.maximumStepMeters).contains(meters), (0...C.maximumStepSeconds).contains(seconds) else { return nil }
        let pace = band(planned).flatMap { band -> (slow: Int, fast: Int)? in
            let slow = Int(band.slow.rounded())
            let fast = Int(band.fast.rounded())
            return C.paceRange.contains(slow) && C.paceRange.contains(fast) ? (slow, fast) : nil
        }
        let active = [.steady, .interval, .stride].contains(kind)
        let inSeries = active && item.reps > 1
        return WatchRunStep(
            kind: kind, meters: meters, seconds: seconds, slow: pace?.slow ?? 0, fast: pace?.fast ?? 0, ring: -1, terrain: .none,
            rep: inSeries ? item.rep : 0, reps: inSeries ? item.reps : 0, heat: active, zone: 0
        )
    }

    private static func kind(_ kind: PlannedStepKind, strides: Bool, intervals: Bool) -> WatchRunStepKind {
        switch kind {
        case .warmup: .warmup
        case .cooldown: .cooldown
        case .recovery, .rest: .recovery
        case .active, .other: strides ? .stride : intervals ? .interval : .steady
        }
    }

    private static func band(_ step: PlannedStep) -> (slow: Double, fast: Double)? {
        guard case let .pace(fastest, slowest)? = step.target else { return nil }
        return (slowest, fastest)
    }

    private static func courseTarget(at position: Double, meters: Double?, in course: CourseAdjustment?) -> CourseTarget? {
        guard let meters, meters > 0 else { return nil }
        return course?.targets.first { target in
            abs(target.startMeters - position) < C.courseToleranceMeters && abs(target.meters - meters) < C.courseToleranceMeters
        }
    }

    private static func terrain(_ terrain: CourseTerrain) -> WatchRunTerrain {
        switch terrain {
        case .climb: .climb
        case .flat: .flat
        case .descent: .descent
        }
    }

    private static func estimatedMeters(_ step: WatchRunStep, rest: Bool) -> Double {
        if step.meters > 0 { return Double(step.meters) }
        guard !rest, step.seconds > 0 else { return 0 }
        let pace = step.slow > 0 ? Double(step.slow + step.fast) / 2 : C.defaultPaces[step.kind] ?? 0
        return pace > 0 ? Double(step.seconds) / pace * C.metersPerKilometer : 0
    }

    private static func intervalRing(_ steps: inout [WatchRunStep], estimates: [Double]) -> [WatchRunSegment] {
        var ring: [WatchRunSegment] = []
        for index in steps.indices where steps[index].kind == .interval {
            steps[index].ring = ring.count
            ring.append(WatchRunSegment(kind: .interval, meters: Int(estimates[index].rounded())))
        }
        return ring
    }

    private static func stageRing(
        _ steps: inout [WatchRunStep], estimates: [Double], bases: [(slow: Double, fast: Double)?], strides: [Bool], rests: [Bool]
    ) -> [WatchRunSegment] {
        var ring: [WatchRunSegment] = []
        for index in steps.indices {
            let step = steps[index]
            guard !strides[index], !rests[index], estimates[index] > 0 else { continue }
            let kind: WatchRunSegmentKind = step.kind == .recovery ? .jog : .stage
            if kind == .stage, index > 0, steps[index - 1].ring >= 0, steps[index - 1].kind == step.kind,
               sameBand(bases[index - 1], bases[index]) {
                steps[index].ring = steps[index - 1].ring
                ring[ring.count - 1].meters += Int(estimates[index].rounded())
                continue
            }
            steps[index].ring = ring.count
            ring.append(WatchRunSegment(kind: kind, meters: Int(estimates[index].rounded())))
        }
        return ring
    }

    private static func sameBand(_ lhs: (slow: Double, fast: Double)?, _ rhs: (slow: Double, fast: Double)?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil): true
        case let (left?, right?): abs(left.slow - right.slow) <= C.sameBandSeconds && abs(left.fast - right.fast) <= C.sameBandSeconds
        default: false
        }
    }

    private static func heatTable(steps: [WatchRunStep], input: WatchRunInput) -> [WatchRunHeat] {
        let paces = steps.filter { $0.heat && $0.kind != .stride && $0.slow > 0 }.map { Double($0.slow + $0.fast) / 2 }
        guard !paces.isEmpty else { return [] }
        let basis = input.heat
        let cap = max(DayAdjustConstants.maximumSeconds - basis.fixedSeconds, 0)
        func seconds(_ share: Double) -> Int {
            min(paces.map { DayAdjust.heatOffset($0, share: share) }.max() ?? 0, cap)
        }
        let applied = seconds(basis.appliedShare)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = input.timeZone
        let hours = basis.hour..<(basis.hour + C.maximumHeatHours)
        return input.forecast.filter { hours.contains($0.hour) }.sorted { $0.hour < $1.hour }.compactMap { hour in
            guard let dewPoint = hour.dewPoint,
                  let start = calendar.date(from: DateComponents(year: input.day.year, month: input.day.month, day: input.day.day, hour: hour.hour))
            else { return nil }
            let share = WeatherAdjustment.heatShare(
                temperature: hour.temperature, dewPoint: dewPoint, radiation: hour.radiation, hotSessions: basis.hotSessions
            )
            let delta = min(max(seconds(share) - applied, -C.deltaLimit), C.deltaLimit)
            return WatchRunHeat(epoch: Int(start.timeIntervalSince1970), delta: delta)
        }
    }
}
