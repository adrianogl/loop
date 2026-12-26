import Insights
import LoopCore
import WorkoutAnalysis

enum BlockVerdict: Equatable {
    case onTarget, passed, faster, slower, heartRateAbove, heartRateBelow, notExecuted, incomplete

    var isGood: Bool { self == .onTarget || self == .passed }
    var isMissed: Bool { self == .notExecuted || self == .incomplete }
}

enum AnalysisSection {
    case fix, good, series, context
}

struct FeedbackIncompleteRun {
    let finding: Finding
    let doneKilometers: String
    let targetKilometers: String
    let percent: Int
    let noun: BlockName

    var position: Int { finding.blockOrdinal ?? 0 }
}

struct FeedbackSession {
    let blocks: [WorkoutBlock]
    let noun: BlockName?
    let series: [BlockSeries]
    let verdicts: [Int: BlockVerdict]
    let main: [Int]
    let findings: [Finding]
    let run: FeedbackIncompleteRun?
    let context: WorkoutFeedbackContext

    var off: [Int] { main.filter { verdicts[$0]?.isGood == false } }
    var isFulfilled: Bool { run == nil && off.isEmpty }
}

struct WorkoutFeedbackContext {
    var score: WorkoutScore?
    var previousDay: Day?
    var temperature: Double?
    var day: Day?
    var today = Day.today()
    var next: TrainerWorkout?
}

struct FeedbackLowerHeartRate {
    let bpm: Int
    let blocks: Int
    let total: Int
    let noun: String

    var isBroad: Bool { blocks * 2 >= total }
}
