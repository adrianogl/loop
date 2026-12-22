import WorkoutAnalysis

enum EffortMetric: Hashable, Sendable {
    case pace, heartRate
}

enum EffortTone: Equatable {
    case good, attention, neutral
}

struct EffortCompareRow: Equatable {
    let title: String
    let first: String
    let last: String
    let difference: String
}

struct EffortCompareTable: Equatable {
    let first: String
    let last: String
    let rows: [EffortCompareRow]
}

struct EffortGroupRow: Equatable {
    let title: String
    let target: String?
    let pace: String
    let heartRate: String
    let status: String
    let tone: EffortTone
}

struct EffortChartCaption: Equatable {
    let start: String
    let target: String?
    let end: String
    let showsBand: Bool
}
