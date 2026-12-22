import FITReader

public enum WorkoutStops {
    private typealias C = WorkoutStopsConstants

    public static func list(
        _ pauses: [RunPause], structure: WorkoutStructure?,
        isCrossing: (RunPause) -> Bool = { _ in false }, isHabitual: (RunPause) -> Bool = { _ in false }
    ) -> [WorkoutStop] {
        merged(pauses)
            .filter { $0.seconds >= C.minimumSeconds }
            .enumerated()
            .map { index, pause in
                WorkoutStop(
                    number: index + 1, startMeters: pause.startMeters, startSeconds: pause.startSeconds, seconds: pause.seconds,
                    latitude: pause.latitude, longitude: pause.longitude,
                    reason: reason(pause, structure: structure, isCrossing: isCrossing, isHabitual: isHabitual)
                )
            }
    }

    public static func pins(_ stops: [WorkoutStop]) -> [WorkoutStopPin] {
        stops.reduce(into: []) { pins, stop in
            guard let latitude = stop.latitude, let longitude = stop.longitude else { return }
            let near = pins.firstIndex {
                StopCrossings.meters(latitude, longitude, $0.latitude, $0.longitude) <= C.mergeMeters
            }
            if let near {
                pins[near].numbers.append(stop.number)
            } else {
                pins.append(WorkoutStopPin(numbers: [stop.number], latitude: latitude, longitude: longitude, reason: stop.reason))
            }
        }
    }

    private static func merged(_ pauses: [RunPause]) -> [RunPause] {
        pauses.sorted { $0.startMeters < $1.startMeters }.reduce(into: []) { result, pause in
            guard let last = result.last, pause.startMeters - last.startMeters < C.mergeMeters else {
                result.append(pause)
                return
            }
            result[result.count - 1].seconds += pause.seconds
        }
    }

    private static func reason(
        _ pause: RunPause, structure: WorkoutStructure?, isCrossing: (RunPause) -> Bool, isHabitual: (RunPause) -> Bool
    ) -> WorkoutStopReason {
        if PlannedStops.isPlannedRest(pause, structure: structure) { return .plannedRest }
        if isCrossing(pause) { return .crossing }
        return isHabitual(pause) ? .habitual : .unknown
    }
}
