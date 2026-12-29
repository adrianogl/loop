import Foundation
import GarminAPI
import Insights
import LoopCore

enum PlannedKind: Equatable {
    case long, intervals, tempo, easy
}

enum BriefingTone: Equatable {
    case good, info, warn, bad
}

struct SimilarRun: Equatable {
    let day: Day
    let kilometers: Double
    let paceSecondsPerKm: Double
    let averageHeartRate: Double?
    let maxHeartRate: Double?
    let aerobicEffect: Double?
    let load: Double?
    let fadeSecondsPerKm: Double?
    var isHeartRateComparable = true
}

enum CourseSuggestionPlan: Equatable {
    case laps(Int)
    case route(String)
}

struct CourseSuggestion: Equatable {
    let name: String
    let lapKilometers: Double
    let plan: CourseSuggestionPlan
    let elevationGain: Double?
    let profile: [Double]
}

struct CompletedCheck: Equatable {
    let kilometers: Double
    let paceSecondsPerKm: Double?
    let averageHeartRate: Double?
    let fadeSecondsPerKm: Double?
    var isBlocks = false
}

struct PlannedRaceContext: Equatable {
    let name: String
    let days: Int
    let longestKilometers: Double
    let longTargetKilometers: Double
}

struct BriefingInput {
    let plan: PlannedWorkout
    let today: Day
    let similar: [SimilarRun]
    var readiness: Int?
    let weekDoneKm: Double
    let weekPlannedKm: Double
    let weekGoalKm: Double?
    let daysSinceHard: Int?
    let race: PlannedRaceContext?
    let course: CourseSuggestion?
    var completed: CompletedCheck?
    var easyBand: PaceBand? = nil
    var goals: [GoalSnapshot] = []
    var zones: PlanZones?
    var gel: GelPlan?
    var loop: BriefingLoopDay?
}

struct BriefingLoopDay: Equatable {
    let isLong: Bool
    let canChange: Bool
    let time: RunTimeRange?
}

struct BriefingStat: Equatable {
    let value: String
    let label: String
}

struct BriefingTag: Equatable {
    let text: String
    let tone: BriefingTone
}

struct BriefingPhase: Equatable {
    let when: String
    let length: String?
    let title: String
    let detail: String
    var zone: Int?
}

struct BriefingRep: Equatable {
    let label: String
    let pace: String
    let heartRate: String?
    let note: String
    var heartBeats: Int?
    var paceSeconds: Double?
}

struct BriefingItem: Equatable {
    let title: String
    let detail: String
    let tone: BriefingTone
}

struct BriefingComparison: Equatable {
    let label: String
    let planned: String
    let done: String
    let ok: Bool
}

struct PlannedExpected: Equatable {
    let rows: [BriefingStat]
    let goalNote: String?
}

struct PlannedBriefing: Equatable {
    let kind: PlannedKind
    let stats: [BriefingStat]
    let summary: String
    let tags: [BriefingTag]
    let phases: [BriefingPhase]
    let reps: [BriefingRep]
    let repsNote: String?
    let progression: String?
    let expectations: [BriefingStat]
    let expectationNote: String?
    let expected: PlannedExpected?
    let attention: [BriefingItem]
    let planB: [BriefingItem]
    let previous: [SimilarRun]
    let previousNote: String?
    let carry: [String]
    let raceNote: String?
    let course: CourseSuggestion?
    let comparison: [BriefingComparison]
    let comparisonNote: String?
    let watchTip: String?
}
