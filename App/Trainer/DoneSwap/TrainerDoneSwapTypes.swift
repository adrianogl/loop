import Insights
import LoopCore

struct TrainerDoneChoiceStart: Equatable {
    let day: Day
    let choice: TrainerDoneChoice
}

enum TrainerReorderStart: Identifiable, Equatable {
    case missed(TrainerMissedFit)
    case done(TrainerDoneChoiceStart)

    var id: String {
        switch self {
        case .missed(let fit): "missed-\(fit.id)"
        case .done(let start): "done-\(start.day.iso)"
        }
    }

    var isDone: Bool {
        if case .done = self { true } else { false }
    }
}

enum TrainerWeekSuggestion: Identifiable, Equatable {
    case reorder(TrainerReorderStart)
    case pickDone(Day)

    var id: String {
        switch self {
        case .reorder(let start): start.id
        case .pickDone(let day): "pick-\(day.iso)"
        }
    }
}
