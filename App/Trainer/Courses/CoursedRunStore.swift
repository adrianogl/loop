import Foundation
import Insights
import Storage
import TrainingCore
import WorkoutAnalysis

struct CoursedRunStore {
    var defaults: UserDefaults = AccountScope.current.defaults

    func all() -> [Day: CoursedRun] {
        guard let data = defaults.data(forKey: CourseLibraryConstants.coursedRunsKey),
              let stored = try? JSONDecoder().decode([String: CoursedRun].self, from: data) else { return [:] }
        return Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in Day(iso: key).map { ($0, value) } })
    }

    func absorb(_ records: [String: TrainerSentRecord]) {
        var stored = Dictionary(uniqueKeysWithValues: all().map { ($0.key.iso, $0.value) })
        var changed = false
        for (key, record) in records where key.hasPrefix(TrainerSendConstants.runKeyPrefix) && record.kind == .run {
            guard let title = record.title else { continue }
            let run = record.courseId.flatMap { id in record.courseTargets.map { CoursedRun(title: title, courseId: id, targets: $0) } }
            guard stored[record.day] != run else { continue }
            stored[record.day] = run
            changed = true
        }
        guard changed, let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(data, forKey: CourseLibraryConstants.coursedRunsKey)
    }

    static func byActivity(_ records: [ActivityRecord], runs: [Day: CoursedRun]) -> [Int64: CoursedRun] {
        guard !runs.isEmpty else { return [:] }
        var result: [Int64: CoursedRun] = [:]
        var used: Set<Day> = []
        for record in records.filter({ ActivityTypeKey.isRun($0.typeKey) }).sorted(by: { $0.start < $1.start }) {
            let day = WorkoutAnalysisContext.day(record)
            guard !used.contains(day), let run = runs[day], let name = record.workoutName,
                  WorkoutTitle.comparisonKey(name) == WorkoutTitle.comparisonKey(run.title) else { continue }
            used.insert(day)
            result[record.activityId] = run
        }
        return result
    }
}
