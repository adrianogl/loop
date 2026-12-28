import Foundation
import GarminAPI
import LoopCore

enum TrainerSendReconciler {
    static func reconcile(_ items: [TrainerSendItem], calendar: [ScheduledWorkoutRef], store: TrainerSendStore) {
        var known = Set(store.orphans() + store.records().values.filter { !$0.isOutsideApp }.map(\.workoutId))
        for item in items {
            if let attempt = store.openAttempt(item.key), let id = createdId(attempt, calendar: calendar, known: known) {
                adopt(attempt, id: id, item: item, store: store)
                known.insert(id)
            }
            let record = store.records()[item.key]
            guard TrainerSendBuilder.status(item, records: store.records()) != .current,
                  let found = matches(day: item.day.iso, title: item.title, calendar: calendar).first(where: { !known.contains($0) }) else { continue }
            var adopted = TrainerSentRecord(workoutId: found, signature: item.signature, day: item.day.iso, kind: item.kind, title: item.kind == .run ? item.title : nil)
            adopted.source = item.source
            adopted.outsideApp = true
            replace(record, with: adopted, key: item.key, store: store)
            known.insert(found)
        }
    }

    static func matches(day: String, title: String, calendar: [ScheduledWorkoutRef]) -> [Int64] {
        let wanted = normalized(title)
        return calendar.filter { $0.day.iso == day && normalized($0.title) == wanted }.map(\.workoutId).sorted()
    }

    private static func createdId(_ attempt: TrainerSendAttempt, calendar: [ScheduledWorkoutRef], known: Set<Int64>) -> Int64? {
        if let created = attempt.created, calendar.contains(where: { $0.workoutId == created && $0.day.iso == attempt.day }) { return created }
        return matches(day: attempt.day, title: attempt.title, calendar: calendar).last { !known.contains($0) && !attempt.existing.contains($0) }
    }

    private static func adopt(_ attempt: TrainerSendAttempt, id: Int64, item: TrainerSendItem, store: TrainerSendStore) {
        let isSame = attempt.signature == item.signature
        let record = TrainerSentRecord(
            workoutId: id, signature: attempt.signature, day: attempt.day, kind: attempt.kind, title: attempt.kind == .run ? attempt.title : nil,
            courseId: isSame ? item.courseId : nil, courseTargets: isSame ? item.courseTargets : nil, source: attempt.source
        )
        replace(store.records()[item.key], with: record, key: item.key, store: store)
    }

    private static func replace(_ previous: TrainerSentRecord?, with record: TrainerSentRecord, key: String, store: TrainerSendStore) {
        store.record(record, key: key)
        guard let previous, !previous.isOutsideApp, previous.workoutId != record.workoutId else { return }
        store.addOrphan(previous.workoutId)
    }

    private static func normalized(_ title: String) -> String {
        title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
