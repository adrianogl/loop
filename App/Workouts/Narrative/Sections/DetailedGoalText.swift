import Foundation
import Insights
import WorkoutAnalysis

enum DetailedGoalText {
    private typealias C = DetailedGoalConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        guard let pace = source.analysis.current.pace, !source.goals.isEmpty else { return [] }
        let gaps = source.goals.map { Int(pace.rounded()) - Int($0.pace.rounded()) }
        let race = source.analysis.kind == .race || beatsTime(source) ? source.analysis.finding(.goal).flatMap { NarrativeNote.sentences($0.text).last } : nil
        if let race { return [source.goals.map { goal($0, isFirst: $0 == source.goals.first) } + [String(format: C.raceFormat, race)]].joinedSentences }
        return Swift.zip(source.goals, gaps).enumerated().map { index, item in
            [goal(item.0, isFirst: index == 0), gap(item.1, source: source)] + (index == gaps.count - 1 ? [closing(gaps, kind: source.analysis.kind, blocks: source.blocks)] : [])
        }.joinedSentences
    }

    private static func beatsTime(_ source: DetailedNarrativeSource) -> Bool {
        let run = source.analysis.current
        let meters = (run.totalKilometers ?? run.kilometers) * WorkoutConstants.metersPerKilometer
        return source.goals.contains { goal in
            timeAtGoalDistance(goalKm: goal.kilometers, distance: meters, seconds: source.seconds).map { $0 <= goal.seconds } ?? false
        }
    }

    static func name(_ goal: DetailedTimeGoal) -> String {
        String(format: C.nameFormat, GoalsText.distanceLabel(goal.kilometers), WorkoutFormat.clock(goal.seconds))
    }

    private static func goal(_ goal: DetailedTimeGoal, isFirst: Bool) -> String {
        String(format: isFirst ? C.firstFormat : C.otherFormat, name(goal), WorkoutFormat.clock(goal.pace))
    }

    private static func gap(_ gap: Int, source: DetailedNarrativeSource) -> String {
        let part = DetailedNarrativeWork(source.blocks).map(\.part) ?? C.whole
        return gap == 0 ? String(format: C.sameFormat, part) : String(format: gap < 0 ? C.fasterFormat : C.slowerFormat, part, WorkoutFormat.paceGap(gap))
    }

    private static func closing(_ gaps: [Int], kind: RunKind, blocks: [DetailedBlock]) -> String {
        let isSlower = gaps.allSatisfy { $0 > 0 }
        let isFaster = gaps.allSatisfy { $0 <= 0 }
        switch kind {
        case .easy: return isSlower ? C.easySlower : C.easyFaster
        case .long: return isSlower ? C.longSlower : C.easyFaster
        case .race: return C.raceOther
        case .tempo, .intervals:
            let isBroken = blocks.reduce(0) { $0 + ($1.role == .series ? $1.reps.count : 0) } > 1
            return isFaster ? (isBroken ? C.workFaster : C.singleFaster) : isSlower ? C.workSlower : C.workMixed
        }
    }
}
