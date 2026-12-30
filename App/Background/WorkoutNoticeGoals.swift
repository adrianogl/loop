import FITReader
import Foundation
import Insights
import Storage
import WorkoutAnalysis

enum WorkoutNoticeGoals {
    private typealias C = WorkoutNoticeConstants

    static func evaluate(record: ActivityRecord, goals: [GoalSnapshot], races: RaceIndex = RaceIndex()) -> WorkoutGoalNotice? {
        guard !goals.isEmpty else { return nil }
        let kind = races.kind(of: record, longGoalKm: goals.filter { $0.kind == .continuousLong }.map(\.distanceKm).min())
        let continuity = kind == .long && goals.contains { $0.kind == .continuousLong } ? self.continuity(record) : nil
        var met: [String] = []
        var note: String?
        for goal in goals {
            switch goal.kind {
            case .continuousLong:
                guard let continuity else { continue }
                if continuity.meetsContinuousGoal(distanceKm: goal.distanceKm, paceSecondsPerKm: goal.paceSecondsPerKm ?? 0) {
                    met.append(title(goal))
                } else if note == nil {
                    note = nearMiss(continuity, goal: goal)
                }
            case .time:
                if meetsTime(record, goal: goal) { met.append(title(goal)) }
            }
        }
        if !met.isEmpty { return WorkoutGoalNotice(metGoals: met) }
        return note.map { WorkoutGoalNotice(note: $0) }
    }

    static func metGoals(record: ActivityRecord, goals: [GoalSnapshot]) -> [String] {
        goals.compactMap { goal in
            switch goal.kind {
            case .time:
                return meetsTime(record, goal: goal) ? title(goal) : nil
            case .continuousLong:
                guard case .continuousLong(let progress) = goal.progress,
                      progress.runs.contains(where: { $0.activityId == record.activityId && $0.met == true }) else { return nil }
                return title(goal)
            }
        }
    }

    private static func continuity(_ record: ActivityRecord) -> RunContinuity? {
        let samples = SampleStore.samples(record)
        return runContinuity(samples)
    }

    private static func title(_ goal: GoalSnapshot) -> String {
        switch goal.kind {
        case .time: GoalsText.title(kind: goal.kind, distanceKm: goal.distanceKm, targetSeconds: goal.targetSeconds)
        case .continuousLong: String(format: GoalsConstants.longTitleFormat, GoalsText.kilometers(goal.distanceKm))
        }
    }

    private static func meetsTime(_ record: ActivityRecord, goal: GoalSnapshot) -> Bool {
        guard let target = goal.targetSeconds,
              let projected = timeAtGoalDistance(goalKm: goal.distanceKm, distance: record.distance, seconds: record.duration) else { return false }
        return projected <= target
    }

    private static func nearMiss(_ continuity: RunContinuity, goal: GoalSnapshot) -> String? {
        let meters = goal.distanceKm * WorkoutConstants.metersPerKilometer
        guard continuity.totalMeters >= meters * C.longNearShare, !continuity.pauses.isEmpty else { return nil }
        let pauses = continuity.pauses.count == 1 ? C.pauseOne : String(format: C.pausesFormat, continuity.pauses.count)
        return String(
            format: C.pauseNoteFormat,
            pauses,
            TodayText.decimal(continuity.longestContinuousMeters / WorkoutConstants.metersPerKilometer, fractionDigits: 1),
            GoalsText.kilometers(goal.distanceKm)
        )
    }
}
