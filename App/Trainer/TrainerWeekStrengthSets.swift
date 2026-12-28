import CoreGraphics
import Insights

struct TrainerWeekStrengthSets: Equatable {
    let blocks: [[Int]]
    let total: Int
    var exercises: Int?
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
            self.init(blocks: [], total: record.done.values.reduce(record.unmatched) { $0 + $1.count })
            return
        }
        self.init(record.plan.blocks.map { block in block.exercises.map { record.done[$0.id]?.count ?? 0 } })
    }

    private init?(_ setsByExercise: [[Int]]) {
        let blocks = setsByExercise.map { $0.filter { $0 > 0 } }.filter { !$0.isEmpty }
        guard !blocks.isEmpty else { return nil }
        self.init(
            blocks: blocks.map { sets in (0..<(sets.max() ?? 0)).map { round in sets.filter { $0 > round }.count } },
            total: blocks.joined().reduce(0, +),
            exercises: blocks.reduce(0) { $0 + $1.count },
            supersets: blocks.filter { $0.count == C.supersetExercises }.count,
            circuits: blocks.filter { $0.count > C.supersetExercises }.count
        )
    }

    func segments(in size: CGSize) -> [CGRect] {
        let gaps = blocks.enumerated().flatMap { blockIndex, rounds in
            rounds.enumerated().flatMap { roundIndex, sets in
                (0..<sets).map { set -> CGFloat in
                    if set > 0 { return C.pairSpacing }
                    if roundIndex > 0 { return C.setSpacing }
                    return blockIndex > 0 ? C.exerciseSpacing : 0
                }
            }
        }
        guard !gaps.isEmpty, size.width > 0 else { return [] }
        let spacing = gaps.reduce(0, +)
        let scale = spacing > 0 ? min(1, size.width * C.maximumSpacingShare / spacing) : 1
        let width = (size.width - spacing * scale) / CGFloat(gaps.count)
        var x: CGFloat = 0
        return gaps.map { gap in
            x += gap * scale
            defer { x += width }
            return CGRect(x: x, y: 0, width: width, height: size.height)
        }
    }
}
