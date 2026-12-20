import Foundation
import GarminAPI
import LoopCore

public enum GelPlanner {
    private typealias C = GelPlanConstants

    public static let minimumMinutes = C.minimumMinutes

    public static func plan(_ input: GelPlanInput) -> GelPlan? {
        guard input.meters > 0, input.seconds > 0 else { return nil }
        let totalMinutes = input.seconds / C.secondsPerMinute
        guard totalMinutes >= C.minimumMinutes else { return nil }
        let secondsPerMeter = input.seconds / input.meters
        let stops = input.stopMeters.filter { $0 > 0 && $0 < input.meters }.sorted()
        let earliestMeters = (C.earliestMinutes * C.secondsPerMinute / secondsPerMeter / C.metersPerKilometer).rounded(.up) * C.metersPerKilometer
        var placed: [(meters: Double, inPause: Bool, moved: Bool)] = []
        var minute = C.firstMinutes
        while minute <= totalMinutes - C.lastWindowMinutes {
            let meters = (minute * C.secondsPerMinute / secondsPerMeter / C.metersPerKilometer).rounded() * C.metersPerKilometer
            if meters >= C.metersPerKilometer, meters < input.meters {
                if let stop = stops.last(where: { $0 <= meters && meters - $0 <= C.pauseReachMeters && $0 >= earliestMeters }) {
                    placed.append((stop, true, false))
                } else {
                    placed.append((meters, false, false))
                }
            }
            minute += C.everyMinutes
        }
        var appliedFade: GelFade?
        let firstGelMeters = C.firstMinutes * C.secondsPerMinute / secondsPerMeter
        if input.isLong, let fade = input.fade, Double(fade.km) * C.metersPerKilometer > firstGelMeters,
           let index = closest(placed.map(\.meters), to: Double(fade.km) * C.metersPerKilometer) {
            let lead = max(earliestMeters, Double(fade.km - TrainerEngineConstants.gelBeforeFadeKm) * C.metersPerKilometer)
            let stop = stops.last { $0 <= lead && lead - $0 <= C.pauseReachMeters && $0 >= earliestMeters }
            let target = stop ?? lead
            if target < placed[index].meters {
                placed[index] = (target, stop != nil, true)
                appliedFade = fade
            }
        }
        var gels: [Gel] = []
        for item in placed.sorted(by: { $0.meters < $1.meters }) {
            if let last = gels.last, abs(last.km * C.metersPerKilometer - item.meters) < C.matchTolerance { continue }
            gels.append(Gel(
                number: gels.count + 1,
                km: item.meters / C.metersPerKilometer,
                minutes: Int((item.meters * secondsPerMeter / C.secondsPerMinute).rounded()),
                inPause: item.inPause,
                movedByFade: item.moved
            ))
        }
        guard !gels.isEmpty else { return nil }
        return GelPlan(gels: gels, totalMeters: input.meters, blocks: stops.isEmpty ? [] : input.blocks, fade: appliedFade)
    }

    public static func lastLongFade(_ history: TrainerHistory, before day: Day? = nil) -> GelFade? {
        let run = history.runs
            .filter { run in run.kind == .long && run.fadeKm != nil && (day.map { run.day < $0 } ?? true) }
            .max(by: { $0.day < $1.day })
        guard let run, let km = run.fadeKm else { return nil }
        return GelFade(day: run.day, km: km)
    }

    public static func input(workout: TrainerWorkout, seconds: Double?, fade: GelFade?) -> GelPlanInput? {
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
            meters: workout.totalMeters, seconds: seconds, stopMeters: route.stops, blocks: route.blocks, isLong: workout.kind == .long, fade: fade
        )
    }

    public static func input(plan: PlannedWorkout, isLong: Bool, fade: GelFade?) -> GelPlanInput? {
        guard let meters = plan.estimatedMeters, meters > 0, let seconds = plan.estimatedSeconds, seconds > 0 else { return nil }
        let secondsPerMeter = seconds / meters
        let stretches: [Double?] = plan.steps.flatMap(\.flattened).map { step in
            step.kind == .rest && step.meters == nil ? nil : step.meters ?? (step.seconds ?? 0) / secondsPerMeter
        }
        let route = route(stretches)
        return GelPlanInput(meters: meters, seconds: seconds, stopMeters: route.stops, blocks: route.blocks, isLong: isLong, fade: fade)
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
