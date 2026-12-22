import Foundation
import LoopCore

enum DSWeekBarState: Equatable {
    case done, today, planned, missed, off
}

struct DSWeekBar: Identifiable, Equatable {
    let day: Day
    let letter: String
    let planned: Double?
    let done: Double?
    let state: DSWeekBarState
    let isToday: Bool
    let accessibility: String
    var hasStrength = false

    var id: Day { day }
    var shown: Double { done ?? planned ?? 0 }
}
