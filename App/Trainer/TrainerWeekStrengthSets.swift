import Insights

enum TrainerWeekStrengthExercise: Equatable {
    case single, sequence
}

struct TrainerWeekStrengthSets: Equatable {
    let exercises: [TrainerWeekStrengthExercise]
    let total: Int
    var supersets = 0
    var circuits = 0
}

extension TrainerWeekStrengthSets {
    private typealias C = TrainerWeekStrengthSetsConstants

    init?(plan: LiveStrengthPlan) {
        self.init(plan.blocks.map { block in block.exercises.map { _ in block.rounds } })
    }

    init?(record: StrengthSetsRecord) {
        guard record.unmatched == 0 else {
            self.init(exercises: [], total: record.done.values.reduce(record.unmatched) { $0 + $1.count })
            return
        }
        self.init(record.plan.blocks.map { block in block.exercises.map { record.done[$0.id]?.count ?? 0 } })
    }

    private init?(_ setsByBlock: [[Int]]) {
        let blocks = setsByBlock.map { $0.filter { $0 > 0 } }.filter { !$0.isEmpty }
        guard !blocks.isEmpty else { return nil }
        self.init(
            exercises: blocks.flatMap { sets in sets.map { _ in sets.count > 1 ? .sequence : .single } },
            total: blocks.joined().reduce(0, +),
            supersets: blocks.filter { $0.count == C.supersetExercises }.count,
            circuits: blocks.filter { $0.count > C.supersetExercises }.count
        )
    }
}
