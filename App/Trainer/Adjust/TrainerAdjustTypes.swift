import Foundation
import Insights
import LoopCore

enum TrainerAdjustChip: String, CaseIterable, Identifiable {
    case changeDay
    case editWorkout
    case reorderWeek
    case lighterWeek
    case pain
    case endWeek

    var id: String { rawValue }
}

enum TrainerAdjustGroup: CaseIterable, Identifiable {
    case workout
    case week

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
    var isEditable = false
    var isMissed = false

    var id: String { day.iso }
}

enum TrainerDayChangeKind: Equatable {
    case undoMove(TrainerWorkoutMove)
    case restoreLong
    case postponeLong
    case move
    case swap
    case placeMissed

    var goesBack: Bool {
        switch self {
        case .undoMove, .restoreLong: true
        case .postponeLong, .move, .swap, .placeMissed: false
        }
    }
}

struct TrainerDayChangeTarget: Equatable, Identifiable {
    let day: Day
    let kind: TrainerDayChangeKind
    let label: String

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
    case changeDay(Day)
    case lightWeek(Day)
    case reorderWeek
    case request(TrainerRequestCategory)
    case endWeek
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
    case placeMissed(TrainerReorderDraft)
    case reclose(Int)
    case endWeek(Day)

    var endsWeek: Bool {
        if case .endWeek = self { true } else { false }
    }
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
    case chat(String?)
    case pain
    case reorder

    var id: String {
        switch self {
        case .edit(let target): "edit-\(target.id)"
        case .chat(let question): "chat-\(question ?? "")"
        case .pain: "pain"
        case .reorder: "reorder"
        }
    }
}
