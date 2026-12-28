import Insights
import LoopCore
import SwiftUI

enum TrainerWeekLaneLoad: Equatable {
    case planned(Int)
    case missed(Int)
    case done(planned: Int?, done: Int?)
}

struct TrainerWeekLaneDetail: Equatable {
    let text: String
    var tone: TrainerBoardTone = .dim
}

struct TrainerWeekLaneData {
    let day: Day
    var isToday = false
    var isRest = false
    var hidesTopLine = false
    let title: Text
    var load: TrainerWeekLaneLoad?
    var zone: Int?
    var intensity: TrainerIntensity?
    var meters: Double?
    var isDistancePending = false
    var detail: TrainerWeekLaneDetail?
    var mark: String?
}
