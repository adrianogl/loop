import Foundation
import Insights
import Metrics
import Storage
import SwiftData
import LoopCore

typealias RaceAnswer = (Int64, ModelContext) throws -> Void

enum RaceRoute: Hashable, Codable {
    case next(UUID)
    case completed(UUID)
}

enum StrategyState: Equatable, Sendable {
    case ok
    case infeasible
    case noGPX
    case noTarget
}

struct StravaRoutePreview: Equatable {
    let data: Data
    let name: String
    let meters: Double
    let elevationGain: Double
    let profile: [GPXPoint]
}

enum StravaRouteState: Equatable {
    case idle
    case loading
    case ready(StravaRoutePreview)
    case failed(String)
}

enum RaceDistanceOption: String, CaseIterable, Identifiable {
    case five, ten, half, full, other

    var id: String { rawValue }
}

enum AssessmentReference: Equatable, Sendable {
    case raceDayProjection
    case todayPrediction
}

enum ChecklistKind: Equatable, Sendable, Codable {
    case vo2max
    case longRun
    case thresholdPace
    case hrv
    case raceDayForm
    case weeklyVolume
    case racePace
    case tuneUp
    case course
    case goal
}

enum ChecklistStatus: Equatable, Sendable, Codable {
    case ok
    case attention
    case missing
}

struct ChecklistItem: Identifiable, Equatable, Sendable, Codable {
    let kind: ChecklistKind
    let title: String
    let detail: String
    let status: ChecklistStatus

    var id: String { title }
}

struct RaceInfo: Equatable, Sendable, Codable {
    let id: UUID
    let name: String
    let day: Day
    let distance: Double
    let goalSeconds: Double?
    let priority: RacePriority
    let city: String?
    let startTime: String?
}

struct RaceRowData: Identifiable, Equatable, Sendable, Codable {
    let id: UUID
    let name: String
    let dateText: String
    let distanceText: String
    let priority: String
    let detailText: String?
    let resultText: String?
    let isPR: Bool
    let isUpcoming: Bool
}

struct RaceSplit: Identifiable, Equatable, Sendable, Codable {
    let index: Int
    let distance: Double
    let pace: Double
    let planned: Double?

    var id: Int { index }
}

struct CompletedRaceSummary: Equatable, Sendable, Codable {
    let info: RaceInfo
    let resultSeconds: Double?
    let resultActivityId: Int64?
    let resultIsSuggestion: Bool
    let eveSeconds: Double?
    let isPR: Bool
    let splits: [RaceSplit]
    let lesson: AnalysisColumns

    var goalSeconds: Double? { info.goalSeconds }
    var resultVsGoalText: String? { RacesText.signedClock(resultSeconds, minus: goalSeconds) }
    var resultVsEveText: String? { RacesText.signedClock(resultSeconds, minus: eveSeconds) }
    var resultVsGoalPhrase: String? { RacesText.gapPhrase(resultSeconds, minus: goalSeconds, target: RacesConstants.goalTarget, equal: RacesConstants.onGoal) }
    var resultVsEvePhrase: String? { RacesText.gapPhrase(resultSeconds, minus: eveSeconds, target: RacesConstants.eveTarget, equal: RacesConstants.onEve) }
    var beatGoal: Bool? { resultSeconds.flatMap { result in goalSeconds.map { result <= $0 } } }
    var eveNote: String? { eveSeconds == nil ? RacesConstants.noEvePrediction : nil }
}

struct GoalSummary: Equatable, Sendable {
    let goalSeconds: Double
    let goalPaceText: String
    let todaySeconds: Double?
    let raceDaySeconds: Double?
    let sentence: String?
}

struct EditorAssessment: Equatable, Sendable {
    let targetPaceText: String
    let reference: AssessmentReference
    let referenceSeconds: Double
    let level: GoalAssessment?
    let sentence: String

    var comparedText: String? {
        guard referenceSeconds > 0 else { return nil }
        return reference == .raceDayProjection ? RacesConstants.comparedRaceDay : RacesConstants.comparedToday
    }
}

struct NextRaceLoad: Sendable, Codable {
    let info: RaceInfo
    let outlook: RaceOutlook
    let target: StrategyTarget?
    let profile: [GPXPoint]?
    let manual: [Int: Double]
    let block: [BlockWeek]
    let checklist: [ChecklistItem]
    let blockReading: String
    let weeklyLongest: [Day: Double]
    let taper: TaperPlan?
}

struct GPXPoint: Equatable, Sendable, Codable {
    let distance: Double
    let altitude: Double
}

struct RaceListLoad: Sendable, Codable {
    let candidates: [RaceCandidate]
    let upcoming: [RaceRowData]
    let completed: [RaceRowData]
    let summaries: [UUID: CompletedRaceSummary]
    let target: RaceTargetData?
    let goals: [GoalSnapshot]
}

struct RaceTargetData: Identifiable, Equatable, Sendable, Codable {
    let id: UUID
    let name: String
    let dateText: String
    let distanceText: String
    let days: Int
    let predictionSeconds: Double?
    let goalSeconds: Double?
    let gapText: String?

    var gapBehind: Bool { (predictionSeconds ?? 0) > (goalSeconds ?? .infinity) }
}

struct RaceResultCandidate: Sendable {
    let activityId: Int64
    let day: Day
    let distance: Double
    let seconds: Double
    let garminPR: Bool
}

struct PaceEditTarget: Identifiable {
    let plan: KmPlan

    var id: Int { plan.index }
}

struct ResultOption: Identifiable, Equatable, Sendable {
    let activityId: Int64
    let title: String
    let dateText: String
    let distanceText: String
    let durationText: String
    let isLinked: Bool

    var id: Int64 { activityId }
}

struct RaceOutlookFacts {
    let today: Double?
    let raceDay: Double?
    let sentence: String?
}
