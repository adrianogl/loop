import Foundation
import Insights
import LoopCore

enum TrainerStartChoice: String, CaseIterable, Identifiable, Sendable {
    case today
    case monday
    case date

    var id: String { rawValue }
}

struct TrainerFocusInfo {
    let name: String
    let description: String
    let volume: String
    let quality: String
    let long: String
    let gain: String
    let cost: String
    let bestWeeks: [Int]
}

struct TrainerFocusFit: Equatable {
    let summary: String
    let caution: String
}

struct TrainerPlanDraft: Equatable {
    var target: TrainerTarget
    var structure: [Int: TrainerDayKind]
    var strength: [TrainerStrengthSession]
    var startMeters: Double
    var peakMeters: Double
    var lightWeeks: [Day]
    var longMode: TrainerLongMode
    var dayPreference: TrainerDayPreference
    var paceOverrides: [TrainerPaceKind: Double]
    var start: Day
    var hills = true

    var next: TrainerNextPlan {
        TrainerNextPlan(
            start: start, target: target, structure: structure, dayPreference: dayPreference, startMeters: startMeters, peakMeters: peakMeters,
            lightWeeks: lightWeeks, longMode: longMode, paceOverrides: paceOverrides, hills: hills
        )
    }
}

struct TrainerPlanReview: Identifiable {
    let id = UUID()
    let draft: TrainerPlanDraft
    let plan: TrainerPlan
    let today: Day
}

struct TrainerReviewLane: Identifiable, Equatable {
    let title: String
    let value: String
    var detail: String?

    var id: String { title + value }
}

struct TrainerReviewWeek: Identifiable, Equatable {
    let id: Int
    let title: String
    let start: String
    let sessions: String
    let detail: String
    let value: String
}

struct TrainerReviewPhase: Identifiable, Equatable {
    let id: Int
    let name: String
    let range: String
    let text: String?
    let weeks: [TrainerReviewWeek]
}
