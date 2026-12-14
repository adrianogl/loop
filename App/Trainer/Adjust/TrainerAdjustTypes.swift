import Foundation
import Insights
import TrainingCore

enum TrainerAdjustChip: String, CaseIterable, Identifiable {
    case reorderWeek
    case swapDay
    case postponeWorkout
    case postponeLong
    case lighterWeek
    case pain
    case littleTime
    case paces
    case goal

    var id: String { rawValue }
}

enum TrainerAdjustGroup: CaseIterable, Identifiable {
    case days
    case load
    case plan

    var id: Self { self }
}

struct TrainerAdjustDayCell: Equatable, Identifiable {
    let day: Day
    let weekday: String
    let title: String
    let detail: String
    let isSelectable: Bool
    let isToday: Bool
    let isDone: Bool

    var id: String { day.iso }
}

struct TrainerAdjustEntry: Identifiable, Equatable {
    var day: Day?
    var chip: TrainerAdjustChip?

    var id: String { [day?.iso ?? "", chip?.rawValue ?? ""].joined(separator: "|") }
}

enum TrainerAdjustFlow: Equatable {
    case editDay(Day)
    case noDay
    case lightWeek(Day)
    case postponeLong(Day)
    case moveWorkout(Day?)
    case reorderWeek
    case request(TrainerRequestCategory)
    case planForm
}

enum TrainerAdjustIntent: Equatable {
    case ask
    case change
}

enum TrainerAdjustSubmit: Equatable {
    case chat(String)
    case swap(TrainerChatSwap)
    case request(TrainerRequestCategory)
}

enum TrainerAdjustAction: Equatable {
    case request(TrainerRequest)
    case lightWeek(Day)
    case swap(TrainerChatSwap)
    case postponeLong(TrainerLongPostpone)
    case restoreLong(TrainerLongPostpone)
    case moveWorkout(from: Day, to: Day)
    case undoMove(TrainerWorkoutMove)
    case reclose(Int)
}

struct TrainerAdjustCell: Equatable {
    let title: String
    let detail: String
}

struct TrainerAdjustRow: Equatable, Identifiable {
    let day: Day
    let label: String
    let before: TrainerAdjustCell
    let after: TrainerAdjustCell
    var reason: String? = nil

    var id: String { day.iso }
}

struct TrainerAdjustProposal: Equatable {
    let action: TrainerAdjustAction
    let summary: String
    let scope: String?
    let rows: [TrainerAdjustRow]
    let hiddenRows: Int
    let warning: TrainerSwapWarning?
    var note: String? = nil
    var choosesDays = false
}

struct TrainerAdjustEditTarget: Identifiable, Equatable {
    let day: Day
    let swap: Day?

    var id: String { day.iso + (swap?.iso ?? "") }
}

enum TrainerAdjustSheet: Identifiable, Equatable {
    case edit(TrainerAdjustEditTarget)
    case planForm
    case chat(String?)
    case pain
    case reorder

    var id: String {
        switch self {
        case .edit(let target): "edit-\(target.id)"
        case .planForm: "planForm"
        case .chat(let question): "chat-\(question ?? "")"
        case .pain: "pain"
        case .reorder: "reorder"
        }
    }
}
