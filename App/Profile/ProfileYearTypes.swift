struct StrengthSetCount: Codable, Equatable, Sendable {
    let activityId: Int64
    let sets: Int
}

enum StrengthSetOutcome: Sendable {
    case counted(StrengthSetCount)
    case skipped
    case blocked
}

enum ProfileYearSets: Equatable {
    case hidden
    case counting
    case total(Int)
}

struct ProfileYearColumn: Equatable, Identifiable {
    let value: String
    let label: String

    var id: String { label }
}
