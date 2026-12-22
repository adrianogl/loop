import WorkoutAnalysis

struct StridePace: Equatable {
    let ordinal: String
    let pace: String
}

struct StridesSummary: Equatable {
    let title: String
    let target: String?
    let paceText: String?
    let status: BlockStatus
    let paces: [StridePace]
    let note: String
    let bar: BlockBar?
}
