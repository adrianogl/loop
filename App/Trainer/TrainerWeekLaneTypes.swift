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

struct TrainerWeekStrengthLaneData: Equatable {
    var day: Day?
    var isToday = false
    var hidesTopLine = false
    let name: String
    var time: String?
    var heartRate: String?
    var sets: TrainerWeekStrengthSets?
    var isDone = false
}

enum TrainerWeekLaneContent {
    case workout(TrainerWeekLaneData)
    case strength(TrainerWeekStrengthLaneData)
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
