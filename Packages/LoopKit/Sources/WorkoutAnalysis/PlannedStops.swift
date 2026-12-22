import FITReader

public enum PlannedStops {
    private typealias C = PlannedStopsConstants

    public static func unplanned(
        _ pauses: [RunPause], structure: WorkoutStructure?, isCrossing: (RunPause) -> Bool = { _ in false }
    ) -> [RunPause] {
        guard structure != nil else { return pauses }
        let windows = restWindows(structure)
        return pauses.filter { pause in
            guard pause.seconds > (isCrossing(pause) ? C.crossingToleratedSeconds : C.toleratedSeconds) else { return false }
            guard let start = pause.startSeconds else { return true }
            return !windows.contains { $0.contains(start) }
        }
    }

    public static func crossings(
        _ pauses: [RunPause], structure: WorkoutStructure?, isCrossing: (RunPause) -> Bool
    ) -> [RunPause] {
        guard structure != nil else { return [] }
        let windows = restWindows(structure)
        return pauses.filter { pause in
            guard isCrossing(pause) else { return false }
            guard let start = pause.startSeconds else { return true }
            return !windows.contains { $0.contains(start) }
        }
    }

    static func isPlannedRest(_ pause: RunPause, structure: WorkoutStructure?) -> Bool {
        guard let start = pause.startSeconds else { return false }
        return restWindows(structure).contains { $0.contains(start) }
    }

    private static func restWindows(_ structure: WorkoutStructure?) -> [ClosedRange<Double>] {
        (structure?.laps ?? [])
            .filter { $0.intensity == .rest || $0.intensity == .recovery }
            .map { ($0.startOffset - C.windowMarginSeconds)...($0.startOffset + $0.timerSeconds + C.windowMarginSeconds) }
    }
}
