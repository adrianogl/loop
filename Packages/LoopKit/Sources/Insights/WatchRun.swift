import Foundation
import GarminAPI
import LoopCore
import WorkoutAnalysis

private typealias C = WatchRunConstants

public enum WatchRun {
    public static func plan(_ input: WatchRunInput) -> WatchRunPlan? {
        let flat = flatten(input.steps)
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
        let label = label(workout: input.workout, title: input.title)
        let blocks = blocks(&steps, flat: flat, estimates: estimates, bases: bases, rests: restFlags, label: label)
        guard blocks.count <= C.maximumBlocks else { return nil }
        let total = Int(estimates.reduce(0, +).rounded())
        return WatchRunPlan(version: C.version, day: input.day.iso, label: label, total: total, steps: steps, blocks: blocks)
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
        case .optionalEasy: return workout.variant == .fartlek ? C.fartlekLabel : C.recoveryLabel
        case .threshold:
            if methods.contains(.racePace) { return C.paceLabel }
            switch workout.variant {
            case .progressiveThreshold?: return C.progressiveLabel
            case .continuousTempo?: return C.tempoLabel
            default: return C.thresholdLabel
            }
        case .vo2max:
            if methods.contains(.goalPace) { return C.paceLabel }
            switch workout.variant {
            case .hills?: return C.hillsLabel
            case .shortReps?: return C.shortRepsLabel
            default: return C.vo2Label
            }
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

    static func flatten(_ steps: [PlannedStep]) -> [WatchRunFlatStep] {
        var result: [WatchRunFlatStep] = []
        var seriesCount = 0
        func walk(_ step: PlannedStep, rep: Int, reps: Int, strides: Bool, series: Int?) {
            guard !step.children.isEmpty else {
                result.append(WatchRunFlatStep(step: step, rep: rep, reps: reps, strides: strides, series: series))
                return
            }
            let count = max(step.repeats, 1)
            var group = series
            if count > 1 {
                group = seriesCount
                seriesCount += 1
            }
            for iteration in 1...count {
                for child in step.children {
                    if count > 1 {
                        walk(child, rep: iteration, reps: count, strides: step.isStrides, series: group)
                    } else {
                        walk(child, rep: rep, reps: reps, strides: strides, series: series)
                    }
                }
            }
        }
        steps.forEach { walk($0, rep: 0, reps: 0, strides: false, series: nil) }
        return result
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
            kind: kind, meters: meters, seconds: seconds, slow: pace?.slow ?? 0, fast: pace?.fast ?? 0, block: 0, terrain: .none,
            rep: inSeries ? item.rep : 0, reps: inSeries ? item.reps : 0, zone: 0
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

    public static func distanceText(_ meters: Int) -> String {
        guard Double(meters) >= C.metersPerKilometer else { return "\(meters) \(C.metersUnit)" }
        let kilometers = (Double(meters) / C.metersPerKilometer).formatted(
            .number.precision(.fractionLength(0...C.kilometerFractionDigits)).grouping(.never).locale(C.decimalLocale)
        )
        return "\(kilometers) \(C.kilometersUnit)"
    }

    private static func blocks(
        _ steps: inout [WatchRunStep], flat: [WatchRunFlatStep], estimates: [Double], bases: [(slow: Double, fast: Double)?], rests: [Bool], label: String
    ) -> [WatchRunBlock] {
        var drafts: [WatchRunBlockDraft] = []
        for index in steps.indices {
            let step = steps[index]
            let series = flat[index].series
            let kind = blockKind(step.kind, inSeries: series != nil)
            let shot = series != nil && kind == .series && step.kind != .recovery
            if var last = drafts.last, joins(last, kind: kind, series: series, base: bases[index], rest: rests[index]) {
                last.meters += estimates[index]
                last.seconds += step.seconds
                if shot, last.shotMeters == nil {
                    last.shotMeters = Int(estimates[index].rounded())
                    last.base = bases[index]
                }
                drafts[drafts.count - 1] = last
            } else {
                drafts.append(WatchRunBlockDraft(
                    kind: kind, series: series, base: series == nil || shot ? bases[index] : nil, rest: rests[index], meters: estimates[index],
                    seconds: step.seconds, reps: series == nil ? 0 : flat[index].reps, shotMeters: shot ? Int(estimates[index].rounded()) : nil,
                    zone: step.zone
                ))
            }
            steps[index].block = drafts.count - 1
        }
        return drafts.map { block($0, label: label) }
    }

    private static func blockKind(_ kind: WatchRunStepKind, inSeries: Bool) -> WatchRunBlockKind {
        if inSeries { return .series }
        switch kind {
        case .warmup: return .warmup
        case .cooldown: return .cooldown
        case .recovery: return .jog
        case .steady, .interval, .stride: return .steady
        }
    }

    private static func joins(
        _ draft: WatchRunBlockDraft, kind: WatchRunBlockKind, series: Int?, base: (slow: Double, fast: Double)?, rest: Bool
    ) -> Bool {
        if let series { return draft.series == series }
        guard draft.series == nil, draft.kind == kind else { return false }
        return kind == .jog ? draft.rest == rest : sameBand(draft.base, base)
    }

    private static func block(_ draft: WatchRunBlockDraft, label: String) -> WatchRunBlock {
        let meters = Int(draft.meters.rounded())
        let pace = draft.base.flatMap { band -> (slow: Int, fast: Int)? in
            let slow = Int(band.slow.rounded())
            let fast = Int(band.fast.rounded())
            return C.paceRange.contains(slow) && C.paceRange.contains(fast) ? (slow, fast) : nil
        }
        let name = String(blockName(draft, meters: meters, label: label).prefix(C.blockNameMaxLength)).trimmingCharacters(in: .whitespaces)
        return WatchRunBlock(kind: draft.kind, meters: meters, slow: pace?.slow ?? 0, fast: pace?.fast ?? 0, reps: draft.reps, name: name)
    }

    private static func blockName(_ draft: WatchRunBlockDraft, meters: Int, label: String) -> String {
        let distance = meters > 0 ? distanceText(meters) : nil
        switch draft.kind {
        case .warmup: return named(C.warmupName, distance)
        case .cooldown: return named(C.cooldownName, distance)
        case .jog: return draft.rest ? named(C.pauseName, draft.seconds > 0 ? durationText(draft.seconds) : nil) : named(C.jogName, distance)
        case .series:
            let shot = draft.shotMeters.flatMap { $0 > 0 ? distanceText($0) : nil }
            return named("\(draft.reps) \(C.seriesSymbol)", shot)
        case .steady:
            let prefix = C.namedZones.contains(draft.zone) ? "\(C.zoneNamePrefix)\(draft.zone)" : C.blockLabels[label] ?? label
            return named(prefix, distance)
        }
    }

    private static func named(_ prefix: String, _ detail: String?) -> String {
        detail.map { "\(prefix) \($0)" } ?? prefix
    }

    private static func durationText(_ seconds: Int) -> String {
        seconds.isMultiple(of: C.secondsPerMinute)
            ? "\(seconds / C.secondsPerMinute) \(C.minutesUnit)"
            : "\(seconds) \(C.secondsUnit)"
    }

    private static func sameBand(_ lhs: (slow: Double, fast: Double)?, _ rhs: (slow: Double, fast: Double)?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil): true
        case let (left?, right?): abs(left.slow - right.slow) <= C.sameBandSeconds && abs(left.fast - right.fast) <= C.sameBandSeconds
        default: false
        }
    }
}
