import Foundation
import GarminAPI
import Insights
import Metrics
import LoopCore

enum TodayRoute: Hashable, Codable {
    case readiness
    case workout(Int64)
    case week
    case lastRun
    case planned(Int64)
    case challenge
    case trainerDay(String)
}

enum TodayWorkoutSource: Equatable {
    case garmin(PlannedWorkout)
    case trainer(TrainerDayRow)
}

struct TodayWorkoutPick: Equatable {
    let today: TodayWorkoutSource?
    let tomorrow: TodayWorkoutSource?
    var strength: [TrainerStrengthLine] = []
}

struct LastRunSummary: Equatable, Sendable, Codable {
    let activityId: Int64
    let title: String
    let dateText: String
    let kilometers: Double?
    let paceSeconds: Double?
    let averageHeartRate: Int?
    let evolution: String?
    let evolutionOnDevice: Bool
    let notice: String?
    let score: Int?
    var day: Day? = nil
    var kind: SessionKind? = nil
    var place: String? = nil
    var durationText: String? = nil
    var elevationGain: Double? = nil
    var splits: [LastRunSplit]? = nil
    var fadeKm: Int? = nil
    var zoneShares: [Double]? = nil
    var heartRateHigh: Bool? = nil
    var similar: [LastRunSimilar]? = nil
    var reading: String? = nil
    var scorePending = false
    var isBlocks: Bool? = nil
    var isFreeRun: Bool? = nil
}

struct TodayGoalStatus: Equatable {
    let text: String
    let good: Bool
}

struct ReadinessDay: Equatable, Sendable, Codable {
    var sleepSeconds: Int?
    var stress: Int?
}

struct TodayLoad: Sendable, Codable {
    let summary: TodaySummary
    let readinessDay: ReadinessDay
    let lastRun: LastRunSummary?
    let raceName: String?
    let weekRuns: [Day: [WeekRun]]
    let recoveryRun: RecoveryRun?
    let reportRuns: [ReportRun]
    let currentRuns: [ReportRun]
    let signals: [DailySignal]
    let goals: [GoalSnapshot]
}

struct TodayWorkoutContext: Equatable {
    let readiness: String
}

struct WeekRun: Identifiable, Equatable, Sendable, Codable {
    let activityId: Int64
    let title: String
    let kilometers: Double
    let score: Int?
    let zoneShares: [Double]

    var id: Int64 { activityId }
}

enum ReadinessGroup {
    case up
    case down
    case baseline
    case missing
}

struct ReadinessFactorRowData: Identifiable, Equatable {
    let component: ReadinessComponent
    let name: String
    let detail: String
    let pointsText: String?
    let points: Double?
    let group: ReadinessGroup

    var valueText: String {
        if let pointsText { return pointsText }
        return group == .missing ? TodayConstants.factorNoData : TodayConstants.factorNoNormal
    }

    var id: ReadinessComponent { component }
}

struct ChartLine: Identifiable {
    let name: String
    let colorKey: ChartColorKey
    let dashed: Bool
    let points: [ChartPoint]

    var id: String { name }
}

enum ChartColorKey {
    case fitness
    case form
    case prediction
    case projection
}

struct ChartPoint: Identifiable, Codable {
    let date: Date
    let value: Double

    var id: Date { date }
}

struct ChartBandPoint: Identifiable, Codable {
    let date: Date
    let low: Double
    let high: Double

    var id: Date { date }
}

extension TodaySummary {
    static var empty: TodaySummary {
        TodaySummary(
            readiness: nil,
            verdict: nil,
            supporting: ReadinessSupport(hrvVsBaseline: nil, sleepScore: nil, acuteChronic: nil, stress: nil),
            fitness: FitnessOutlook(history: [], projection: [], peakFitness: nil, raceDayForm: nil),
            race: RaceOutlook(
                distance: 0, label: "", today: nil, raceDay: nil, yearAgo: nil, series: [], projection: [],
                goalSeconds: nil, goalCrossing: .noGoal, assessment: nil
            ),
            raceCountdownDays: nil,
            racePriority: nil,
            week: WeekVolume(perDay: [:], total: 0, lastWeek: 0, average4Weeks: 0),
            predictions: [],
            lastRunId: nil
        )
    }
}

enum PlannedWorkoutShape: CaseIterable {
    case continuous
    case intervals
    case long
}

struct ReadinessPreviewSeen: Codable, Equatable {
    let day: String
    let score: Int
    let pending: [ReadinessComponent]
}

struct TodayAnswerWorkout: Equatable {
    let name: String
    var kilometers: Double?
}

struct TodayAnswerInput: Equatable {
    var today: TodayAnswerWorkout?
    var todayDone = false
    var tomorrow: TodayAnswerWorkout?
    var tomorrowHidden = false
    var tomorrowStrength = false
    var liveStrength: String?
    var hasPlan = true
    var stage: ReadinessStage = .final
    var verdict: ReadinessVerdict?
    var daysSinceLastRun: Int?
}

struct TodayAnswer: Equatable {
    let primary: String
    let secondary: String?
}
