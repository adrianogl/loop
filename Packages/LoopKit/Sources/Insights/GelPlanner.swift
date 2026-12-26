import Foundation
import GarminAPI
import LoopCore

public enum GelPlanner {
    private typealias C = GelPlanConstants

    public static let minimumMinutes = C.minimumMinutes
    public static let gramsPerGel = C.gramsPerGel
    public static let defaultGramsPerGel = C.defaultGramsPerGel

    private typealias Placement = (meters: Double, inPause: Bool, moved: Bool)

    public static func intervalMinutes(grams: Int) -> Double {
        let minutes = Double(clamped(grams)) / C.targetGramsPerHour * C.minutesPerHour
        return max(C.earliestMinutes, (minutes / C.intervalStepMinutes + C.roundingTolerance).rounded(.down) * C.intervalStepMinutes)
    }

    public static func clamped(_ grams: Int) -> Int {
        min(max(grams, C.gramsPerGel.lowerBound), C.gramsPerGel.upperBound)
    }

    public static func isLongEnough(seconds: Double) -> Bool {
        seconds >= C.minimumMinutes * C.secondsPerMinute
    }

    public static func earliestKilometer(secondsPerKilometer: Double) -> Int {
        Int((C.earliestMinutes * C.secondsPerMinute / secondsPerKilometer - C.roundingTolerance).rounded(.up))
    }

    public static func plan(_ input: GelPlanInput) -> GelPlan? {
        guard input.meters > 0, input.seconds > 0 else { return nil }
        let totalMinutes = input.seconds / C.secondsPerMinute
        guard isLongEnough(seconds: input.seconds) else { return nil }
        let grams = clamped(input.gramsPerGel)
        let minutesPerKm = totalMinutes / (input.meters / C.metersPerKilometer)
        let (times, spacing) = schedule(totalMinutes: totalMinutes, grams: grams)
        let earliestKm = earliestKilometer(secondsPerKilometer: minutesPerKm * C.secondsPerMinute)
        let latestKm = Int(((totalMinutes - C.lastWindowMinutes) / minutesPerKm + C.roundingTolerance).rounded(.down))
        let kilometers = wholeKilometers(times.map { $0 / minutesPerKm }, from: max(1, earliestKm), through: latestKm)
        guard let firstMinute = times.first, !kilometers.isEmpty else { return nil }

        let earliestMeters = Double(earliestKm) * C.metersPerKilometer
        let stops = input.stopMeters.filter { $0 > 0 && $0 < input.meters }.sorted()
        var placed: [Placement] = []
        for kilometer in kilometers {
            let meters = Double(kilometer) * C.metersPerKilometer
            if let stop = pause(before: meters, stops: stops, earliest: earliestMeters), !isTaken(stop, by: placed) {
                placed.append((stop, true, false))
            } else {
                placed.append((meters, false, false))
            }
        }
        let fade = input.isLong ? input.fade : nil
        let appliedFade = fade.flatMap { fade in
            Double(fade.km) > firstMinute / minutesPerKm && advance(&placed, for: fade, stops: stops, earliest: earliestMeters) ? fade : nil
        }
        let gels = placed.sorted { $0.meters < $1.meters }.enumerated().map { index, item in
            Gel(
                number: index + 1, km: item.meters / C.metersPerKilometer, minutes: Int((item.meters / C.metersPerKilometer * minutesPerKm).rounded()),
                inPause: item.inPause, movedByFade: item.moved
            )
        }
        return GelPlan(
            gels: gels, totalMeters: input.meters, totalSeconds: input.seconds, gramsPerGel: grams, spacing: spacing,
            blocks: stops.isEmpty ? [] : input.blocks, fade: appliedFade
        )
    }

    private static func schedule(totalMinutes: Double, grams: Int) -> (times: [Double], spacing: GelSpacing) {
        let interval = intervalMinutes(grams: grams)
        let last = totalMinutes - C.lastWindowMinutes
        let hours = totalMinutes / C.minutesPerHour
        let minimum = Int((C.minimumGramsPerHour * hours / Double(grams) - C.roundingTolerance).rounded(.up))
        let maximum = Int((C.maximumGramsPerHour * hours / Double(grams) + C.roundingTolerance).rounded(.down))
        let regular = Array(stride(from: interval, through: last + C.roundingTolerance, by: interval).prefix(maximum))
        guard regular.count < minimum else {
            return (regular, GelSpacing(minutes: Int(interval), isSpread: false))
        }
        let gap = (last - C.earliestMinutes) / Double(max(minimum - 1, 1))
        return ((0..<minimum).map { C.earliestMinutes + Double($0) * gap }, GelSpacing(minutes: Int(gap.rounded()), isSpread: true))
    }

    private static func wholeKilometers(_ exact: [Double], from first: Int, through last: Int) -> [Int] {
        guard last >= first else { return [] }
        var kilometers = exact.prefix(last - first + 1).map { min(max(Int($0.rounded()), first), last) }
        for index in kilometers.indices.dropFirst() { kilometers[index] = max(kilometers[index], kilometers[index - 1] + 1) }
        var limit = last
        for index in kilometers.indices.reversed() {
            kilometers[index] = min(kilometers[index], limit)
            limit = kilometers[index] - 1
        }
        return kilometers
    }

    private static func pause(before meters: Double, stops: [Double], earliest: Double) -> Double? {
        stops.last { $0 <= meters && meters - $0 <= C.pauseReachMeters && $0 >= earliest }
    }

    private static func isTaken(_ meters: Double, by placed: [Placement]) -> Bool {
        placed.contains { abs($0.meters - meters) < C.matchTolerance }
    }

    private static func advance(_ placed: inout [Placement], for fade: GelFade, stops: [Double], earliest: Double) -> Bool {
        guard let index = closest(placed.map(\.meters), to: Double(fade.km) * C.metersPerKilometer) else { return false }
        let lead = max(earliest, Double(fade.km - TrainerEngineConstants.gelBeforeFadeKm) * C.metersPerKilometer)
        let stop = pause(before: lead, stops: stops, earliest: earliest).flatMap { isTaken($0, by: placed) ? nil : $0 }
        let target = stop ?? lead
        guard target < placed[index].meters, !isTaken(target, by: placed) else { return false }
        placed[index] = (target, stop != nil, true)
        return true
    }

    public static func lastLongFade(_ history: TrainerHistory, before day: Day? = nil) -> GelFade? {
        let run = history.runs
            .filter { run in run.kind == .long && run.fadeKm != nil && (day.map { run.day < $0 } ?? true) }
            .max(by: { $0.day < $1.day })
        guard let run, let km = run.fadeKm else { return nil }
        return GelFade(day: run.day, km: km)
    }

    public static func input(workout: TrainerWorkout, seconds: Double?, fade: GelFade?, gramsPerGel: Int = defaultGramsPerGel) -> GelPlanInput? {
        guard workout.kind != .off, workout.totalMeters > 0, let seconds, seconds > 0 else { return nil }
        var stretches: [Double?] = []
        for step in workout.steps {
            if step.restSeconds != nil, step.meters == 0, step.repeats <= 1 {
                stretches.append(nil)
            } else {
                stretches.append(step.meters * Double(max(step.repeats, 1)))
            }
        }
        let route = route(stretches)
        return GelPlanInput(
            meters: workout.totalMeters, seconds: seconds, stopMeters: route.stops, blocks: route.blocks, isLong: workout.kind == .long, fade: fade,
            gramsPerGel: gramsPerGel
        )
    }

    public static func input(plan: PlannedWorkout, isLong: Bool, fade: GelFade?, gramsPerGel: Int = defaultGramsPerGel) -> GelPlanInput? {
        guard let meters = plan.estimatedMeters, meters > 0, let seconds = plan.estimatedSeconds, seconds > 0 else { return nil }
        let secondsPerMeter = seconds / meters
        let stretches: [Double?] = plan.steps.flatMap(\.flattened).map { step in
            step.kind == .rest && step.meters == nil ? nil : step.meters ?? (step.seconds ?? 0) / secondsPerMeter
        }
        let route = route(stretches)
        return GelPlanInput(meters: meters, seconds: seconds, stopMeters: route.stops, blocks: route.blocks, isLong: isLong, fade: fade, gramsPerGel: gramsPerGel)
    }

    private static func closest(_ values: [Double], to target: Double) -> Int? {
        values.indices.min { lhs, rhs in
            let left = abs(values[lhs] - target)
            let right = abs(values[rhs] - target)
            return left == right ? lhs > rhs : left < right
        }
    }

    private static func route(_ stretches: [Double?]) -> (stops: [Double], blocks: [GelRouteBlock]) {
        var covered = 0.0
        var stops: [Double] = []
        var blocks: [GelRouteBlock] = []
        var segment: [Double] = []
        func close() {
            let distances = segment.filter { $0 > 0 }
            let start = covered - distances.reduce(0, +) + (distances.count > 1 ? distances[0] : 0)
            if covered > start { blocks.append(GelRouteBlock(startMeters: start, endMeters: covered)) }
            segment = []
        }
        for stretch in stretches {
            guard let stretch else {
                close()
                stops.append(covered)
                continue
            }
            segment.append(stretch)
            covered += stretch
        }
        close()
        return (stops, blocks)
    }
}
