import WorkoutAnalysis

enum EffortMetric: Hashable, Sendable {
    case pace, heartRate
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

struct EffortChartCaption: Equatable {
    let start: String
    let target: String?
    let end: String
    let showsBand: Bool
}
