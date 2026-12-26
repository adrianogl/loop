import Insights

enum StrengthSetsOrigin: String, Codable, Sendable {
    case live, garmin
}

struct StrengthSetsRecord: Codable, Equatable, Sendable {
    let activityId: Int64
    let origin: StrengthSetsOrigin
    let plan: LiveStrengthPlan
    let done: [String: [LiveStrengthSetResult]]
    var unmatched = 0
}

enum StrengthSetsState: Equatable, Sendable {
    case loading, failed, none
    case recorded(StrengthSetsRecord)

    var record: StrengthSetsRecord? {
        if case .recorded(let record) = self { record } else { nil }
    }
}
