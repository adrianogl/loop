import Foundation

enum TrainerDayTab: Hashable, Sendable {
    case planned
    case done
}

struct TrainerDayRun: Identifiable, Equatable {
    let activityId: Int64
    let meters: Double
    let label: String

    var id: Int64 { activityId }
}

struct TrainerDayTabState: Equatable {
    let tab: TrainerDayTab
    let plannedEnabled: Bool
    let doneEnabled: Bool
    let activityId: Int64?
    let runs: [TrainerDayRun]

    var showsRunPicker: Bool { tab == .done && runs.count > 1 }
}
