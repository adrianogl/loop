import Foundation
import LoopCore

struct WeekClosingDay: Codable, Equatable {
    let day: String
    let zone: Int?
    let plannedLoad: Int?
    let doneLoad: Int?
    let plannedKm: Double?
    let doneKm: Double?
}

struct WeekClosing: Codable, Equatable, Identifiable {
    let start: String
    let number: Int?
    let nextNumber: Int?
    var updatedAt: Date
    let payload: WeeklyEmailPayload
    let load: Int?
    let plannedLoad: Int?
    let days: [WeekClosingDay]
    let longClosed: Bool?
    let isShareable: Bool
    let planStamp: Int?

    var id: String { start }
}

struct WeekClosingDocument: Codable, Equatable {
    var weeks: [WeekClosing]

    static let empty = WeekClosingDocument(weeks: [])
}

struct WeekClosingKey: Equatable {
    let start: Day
    let today: Day
    let isLast: Bool
    let revision: Int
    let data: SyncDataToken
    let persists: Bool
}

struct WeekClosingRun {
    let key: WeekClosingKey
    let task: Task<Void, Never>
}

struct WeekClosingRunRow: Identifiable, Equatable {
    let day: Day
    let title: String
    let isRest: Bool
    let load: TrainerWeekLaneLoad?
    let zone: Int?
    let planned: String
    let done: String
    let doneTone: TrainerBoardTone
    let kilometers: Double?
    let isPending: Bool
    let score: Int?
    let note: String?
    let route: TrainerRoute?

    var id: Day { day }
}

struct WeekClosingStrengthRow: Identifiable, Equatable {
    let id: Int
    let day: Day
    let title: String
    let source: String
    let done: String
    let tone: TrainerBoardTone
    let route: TrainerRoute?
}

struct WeekClosingRows {
    let runs: [WeekClosingRunRow]
    let strength: [WeekClosingStrengthRow]
    let extras: [WorkoutRowData]
}

struct WeekClosingNumber: Identifiable, Equatable {
    let title: String
    let value: String
    let suffix: String

    var id: String { title }
}

struct WeekClosingHeader: Equatable {
    let start: Day
    let title: String
    let detail: String
    let closing: WeekClosing?
}
