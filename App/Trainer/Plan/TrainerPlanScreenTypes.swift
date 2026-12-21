import Foundation

struct TrainerPlanRunSummary: Equatable {
    let title: String
    let support: String?
    let days: String
    let long: String
    let zones: String
    let lightWeeks: String
}

struct TrainerPlanStrengthSummary: Equatable {
    let validity: String?
    let title: String
    let support: String?
    let trainer: String?
    let mfit: String?
}

struct TrainerPlanWatchSummary: Equatable {
    let device: String
    let title: String
    let support: String
    let nextPublish: String
    let note: String
}

struct TrainerWatchLaneRow: Equatable, Hashable {
    let title: String
    var detail: String? = nil
    let value: String
}

struct TrainerPlanHistorySummary: Equatable {
    let changes: String?
    let changeCount: Int
    let hasCycleAnalysis: Bool
    let previousCycles: Int
}

struct TrainerWatchToggles: Equatable {
    var run: Bool
    var strength: Bool
}

enum TrainerPlanSheet: Identifiable {
    case newPlan, editPlan, longMode, zones, lightWeeks, send, days, publishTime
    case adjust(TrainerAdjustEntry)
    case strengthForm(StrengthPlanFormRequest)

    var id: String {
        switch self {
        case .newPlan: "newPlan"
        case .editPlan: "editPlan"
        case .longMode: "longMode"
        case .zones: "zones"
        case .lightWeeks: "lightWeeks"
        case .send: "send"
        case .days: "days"
        case .publishTime: "publishTime"
        case .adjust(let entry): "adjust-\(entry.id)"
        case .strengthForm(let request): "strength-\(request.id)"
        }
    }
}
