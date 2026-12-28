import Foundation
import LoopCore

enum DSWeekBarState: Equatable {
    case done, today, planned, missed, off
}

enum DSWeekUnitPlacement: Equatable {
    case besideNumber, rowStart
}

struct DSWeekStrength: Equatable {
    let title: String
    let minutes: Int?
    let isDone: Bool
}

struct DSWeekBar: Identifiable, Equatable {
    let day: Day
    let letter: String
    let planned: Double?
    let done: Double?
    let state: DSWeekBarState
    let isToday: Bool
    let accessibility: String
    var strength: DSWeekStrength?

    var id: Day { day }
    var shown: Double { done ?? planned ?? 0 }
}
