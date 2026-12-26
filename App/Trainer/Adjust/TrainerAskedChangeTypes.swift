import Insights
import LoopCore

enum TrainerAskedChange: Equatable, Sendable {
    case swap(Day, Day)
    case move(from: Day, to: Day)
    case edit(Day)
    case lightWeek(Day)
    case request(TrainerRequestCategory, from: Day?, until: Day?)
    case question(String)
}

enum TrainerAskedAction: String, CaseIterable, Decodable, Sendable {
    case swapDays, changeDay, shorten, lightWeek, pain, travel, fatigue, moreTime, goalChanged, unclear

    var category: TrainerRequestCategory? {
        switch self {
        case .pain: .pain
        case .travel: .travel
        case .fatigue: .fatigue
        case .moreTime: .moreTime
        case .goalChanged: .goalChanged
        case .swapDays, .changeDay, .shorten, .lightWeek, .unclear: nil
        }
    }
}

struct TrainerAskedDay: Equatable, Sendable {
    let day: Day
    let weekday: String
    let workout: String
}

struct TrainerAskedReply: Decodable, Equatable, Sendable {
    let action: TrainerAskedAction
    let days: [Int]
    let question: String
}
