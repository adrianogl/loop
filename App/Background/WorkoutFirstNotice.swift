import Foundation
import LoopCore
import WorkoutAnalysis

enum WorkoutFirstNotice {
    private typealias C = WorkoutNoticeConstants

    static func body(distance: Double?, duration: TimeInterval) -> String {
        let clock = WorkoutFormat.clock(duration)
        guard let distance, distance > 0 else { return String(format: C.firstStageDurationFormat, clock) + C.firstStageSuffix }
        let pace = WorkoutFormat.clock(duration / (distance / WorkoutConstants.metersPerKilometer))
        return String(format: C.firstStageStatsFormat, WorkoutFormat.kilometers(distance), clock, pace) + C.firstStageSuffix
    }

    static func id(start: Date) -> String {
        C.idPrefix + C.firstStageIdInfix + String(Int(start.timeIntervalSince1970))
    }

    static func finalId(activityId: Int64, firstStageStart: Date?) -> String {
        firstStageStart.map(id(start:)) ?? C.idPrefix + String(activityId)
    }

    static func firstStageStart(runStart: Date?, firstStageStarts: [Date], runStarts: [Date], tolerance: TimeInterval) -> Date? {
        guard let runStart, let nearest = closest(to: runStart, in: firstStageStarts, tolerance: tolerance) else { return nil }
        let gap = abs(nearest.timeIntervalSince(runStart))
        let otherRunIsCloser = runStarts.contains { $0 != runStart && abs(nearest.timeIntervalSince($0)) < gap }
        return otherRunIsCloser ? nil : nearest
    }

    static func shouldSend(start: Date, end: Date, sent: [Date], runs: [FinishedRun], notified: Set<Int64>, tolerance: TimeInterval) -> Bool {
        guard !sent.contains(start) else { return false }
        return !runs.contains {
            notified.contains($0.activityId) && ActivityTypeKey.isRun($0.typeKey)
                && abs($0.start.timeIntervalSince(start)) <= tolerance && abs($0.end.timeIntervalSince(end)) <= tolerance
        }
    }

    static func remember(_ start: Date, in sent: [Date], limit: Int) -> [Date] {
        Array((sent + [start]).suffix(limit))
    }

    static func consume(_ start: Date, in sent: [Date]) -> [Date] {
        sent.filter { $0 != start }
    }

    private static func closest(to date: Date, in dates: [Date], tolerance: TimeInterval) -> Date? {
        dates
            .filter { abs($0.timeIntervalSince(date)) <= tolerance }
            .min { abs($0.timeIntervalSince(date)) < abs($1.timeIntervalSince(date)) }
    }
}
