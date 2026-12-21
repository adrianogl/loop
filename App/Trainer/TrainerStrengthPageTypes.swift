import Foundation

struct TrainerStrengthWeekRow: Identifiable, Equatable {
    let id: String
    let weekday: String
    let title: String
    let origin: String
    var route: TrainerRoute?
    var isDone = false
    var isToday = false
}

struct TrainerStrengthSourceRow: Identifiable, Equatable {
    let title: String
    var detail: String?
    let value: String

    var id: String { title }
}

enum TrainerClaudeStrengthLayout: Equatable {
    case plan
    case page
}
