import Insights

enum StrengthTopicBuilder {
    private typealias T = StrengthPageText
    private typealias C = StrengthPageConstants

    static func topics(_ record: StrengthSetsRecord, minutes: Int?, previousBest: [String: Double], next: [LiveStrengthNextLoad]) -> [SummaryTopic] {
        let exercises = record.plan.blocks.flatMap { block in block.exercises.map { (exercise: $0, rounds: block.rounds, sets: record.done[$0.id] ?? []) } }
        let records = recordGains(exercises.map { ($0.exercise, $0.sets) }, previousBest: previousBest)
        let recordKeys = Set(records.map(\.exercise.loadKey))
        var short: [SummaryTopic] = []
        var heavier: [SummaryTopic] = []
        var lighter: [SummaryTopic] = []
        for item in exercises {
            if let topic = shortTopic(item.exercise, sets: item.sets, next: next) { short.append(topic) }
            guard let planned = item.exercise.weight, let top = item.sets.compactMap(\.weight).max() else { continue }
            switch StrengthOverview.change(item.exercise, rounds: item.rounds, done: item.sets) {
            case .heavier where !recordKeys.contains(item.exercise.loadKey):
                heavier.append(SummaryTopic(mark: .standout, title: T.loadTitle(item.exercise.name, isHeavier: true), detail: T.loadDetail(done: top, planned: planned)))
            case .lighter:
                lighter.append(SummaryTopic(mark: .attention, title: T.loadTitle(item.exercise.name, isHeavier: false), detail: T.loadDetail(done: top, planned: planned)))
            default: break
            }
        }
        let first = [completion(record, exercises: exercises.map { ($0.exercise.name, $0.sets.count, $0.rounds) }, minutes: minutes)]
            + (records.first.map { [recordTopic($0, others: records.count - 1)] } ?? [])
        let main = [short.first, lighter.first, heavier.first].compactMap { $0 }
        let spare = Array(short.dropFirst()) + lighter.dropFirst() + heavier.dropFirst()
        let topics = Array((first + main + spare).prefix(C.maximumTopics))
        guard topics.count == 1, allAsPlanned(exercises.map { ($0.exercise, $0.sets) }) else { return topics }
        return topics + [SummaryTopic(mark: .good, title: T.asPlannedTitle, detail: T.asPlannedDetail)]
    }

    private static func completion(_ record: StrengthSetsRecord, exercises: [(name: String, done: Int, planned: Int)], minutes: Int?) -> SummaryTopic {
        let missing = exercises.filter { $0.done < $0.planned }
        let done = exercises.reduce(0) { $0 + $1.done }
        guard !missing.isEmpty else { return SummaryTopic(mark: .good, title: T.completeTitle, detail: T.completeDetail(sets: done, minutes: minutes)) }
        if record.unmatched > 0 {
            return SummaryTopic(mark: .attention, title: T.unidentifiedTitle(done, record.plan.totalSets), detail: T.unmatched(record.unmatched))
        }
        return SummaryTopic(
            mark: .attention, title: T.missingTitle(missing.reduce(0) { $0 + $1.planned - $1.done }), detail: T.missingDetail(missing)
        )
    }

    private static func recordGains(
        _ exercises: [(exercise: LiveStrengthExercise, sets: [LiveStrengthSetResult])], previousBest: [String: Double]
    ) -> [(exercise: LiveStrengthExercise, top: Double, gain: Double)] {
        var seen: Set<String> = []
        return exercises.compactMap { item -> (exercise: LiveStrengthExercise, top: Double, gain: Double)? in
            guard let best = previousBest[item.exercise.id], let top = item.sets.compactMap(\.weight).max(), top > best else { return nil }
            return (item.exercise, top, top - best)
        }
        .sorted { $0.gain > $1.gain }
        .filter { seen.insert($0.exercise.loadKey).inserted }
    }

    private static func recordTopic(_ record: (exercise: LiveStrengthExercise, top: Double, gain: Double), others: Int) -> SummaryTopic {
        SummaryTopic(mark: .standout, title: T.recordTitle(record.exercise.name), detail: T.recordDetail(record.top, gain: record.gain, others: others))
    }

    private static func shortTopic(_ exercise: LiveStrengthExercise, sets: [LiveStrengthSetResult], next: [LiveStrengthNextLoad]) -> SummaryTopic? {
        let isTimed = exercise.kind == .timed
        guard let target = isTimed ? exercise.seconds : exercise.reps else { return nil }
        let gaps = sets.enumerated().compactMap { index, set -> (index: Int, missing: Int)? in
            guard let value = isTimed ? set.seconds : set.reps, value < target, StrengthOverview.fit(exercise, set: set) == .below else { return nil }
            if let planned = exercise.weight, let weight = set.weight, weight != planned { return nil }
            return (index, target - value)
        }
        guard !gaps.isEmpty else { return nil }
        let kept = next.first { $0.loadKey == exercise.loadKey && !$0.rises }?.next
        return SummaryTopic(
            mark: .attention, title: T.shortTitle(gaps.reduce(0) { $0 + $1.missing }, isTimed: isTimed, name: exercise.name),
            detail: T.shortDetail(indexes: gaps.map(\.index), total: sets.count, keeps: kept)
        )
    }

    private static func allAsPlanned(_ exercises: [(exercise: LiveStrengthExercise, sets: [LiveStrengthSetResult])]) -> Bool {
        exercises.allSatisfy { item in
            (item.exercise.weight != nil || StrengthOverview.isBodyweight(item.exercise))
                && item.sets.allSatisfy { StrengthOverview.fit(item.exercise, set: $0) == .asPlanned }
        }
    }
}
