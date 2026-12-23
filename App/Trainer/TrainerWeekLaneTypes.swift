import LoopCore
import SwiftUI

enum TrainerWeekLaneLoad: Equatable {
    case planned(Int)
    case done(planned: Int?, done: Int?)
}

struct TrainerWeekLaneData {
    let day: Day
    var isToday = false
    var hidesTopLine = false
    let title: Text
    var load: TrainerWeekLaneLoad?
    var zone: Int?
    var meters: Double?
    var time: String?
    var status: TrainerBoardStatus?
}
