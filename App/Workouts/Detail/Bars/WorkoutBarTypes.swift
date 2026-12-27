import FITReader
import WorkoutAnalysis

enum TargetFit: Equatable, Sendable {
    case onTarget, above, below, none
}

enum WorkoutBarMetric: Hashable, Sendable {
    case pace, heartRate
}

enum WorkoutSectionKind: Equatable {
    case warmup, strides, repeats, continuous, free, single, cooldown
}

struct WorkoutBar: Identifiable, Equatable {
    let id: Int
    let name: String
    let shortName: String
    let isPause: Bool
    let block: WorkoutBlock
    let fit: TargetFit
    var kilometers: [WorkoutBlock] = []
    var number: Int?
    var detail: StretchDetail?

    var target: StepTarget? { isPause ? nil : block.prescribed?.target }
    var isMissing: Bool { block.status == .notExecuted || block.seconds <= 0 }
}

struct WorkoutBarAverages: Equatable {
    let paceSeconds: Double?
    let heartRate: Int?
}

struct WorkoutSection: Identifiable, Equatable {
    let id: Int
    let kind: WorkoutSectionKind
    let title: String
    let chartTitle: String
    let target: StepTarget?
    let positions: [Int]
    var bars: [WorkoutBar]
    let averages: WorkoutBarAverages

    var isMain: Bool { kind == .repeats || kind == .single || kind == .continuous || kind == .free }
    var efforts: [WorkoutBar] { bars.filter { !$0.isPause } }
    var pauses: [WorkoutBar] { bars.filter(\.isPause) }
    var hasTiles: Bool { efforts.count > 1 && kind != .warmup && kind != .cooldown }
}

struct WorkoutBarGroup: Identifiable, Equatable {
    let id: Int
    let title: String
    let bars: [WorkoutBar]
    let averages: WorkoutBarAverages
}

struct WorkoutBarLegendItem: Equatable {
    enum Mark: Equatable { case onTarget, above, below, pause }

    let mark: Mark
    let text: String
}
