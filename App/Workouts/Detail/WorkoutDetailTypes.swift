import Storage
import Foundation
import Insights
import TrainingCore
import WorkoutAnalysis

struct WorkoutSummary: Equatable {
    let title: String
    let dateText: String
    let subtitle: String
    let distanceText: String?
    let durationText: String?
    let paceText: String?
    let averageHeartRateText: String?
    let elevationText: String?
    let loadText: String?
    let hasPrescription: Bool
    var bestKilometerText: String? = nil
    var maxHeartRateText: String? = nil
    var loadCaption = TrainingLoadConstants.plain
    var paceSeconds: Double? = nil
}

struct ComparisonRow: Identifiable, Equatable, Sendable, Codable {
    let activityId: Int64
    let dateText: String
    let isCurrent: Bool
    let paceText: String?
    let heartRateText: String?
    let inTargetText: String?
    let secondsPerKilometer: Double?
    let heartRate: Double?

    var id: Int64 { activityId }
}

enum BlockMetric: Equatable {
    case speed, heartRate
}

struct BlockBar: Equatable {
    let metric: BlockMetric
    let band: ClosedRange<Double>?
    let actual: ClosedRange<Double>?
    let valueText: String?
    var flat: ClosedRange<Double>? = nil
}

struct ScaledBars: Equatable {
    let blocks: [BlockBar]
    let kilometers: [Int: [BlockBar]]
}

struct ZoneBand: Equatable {
    let zone: Int
    let low: Double
    let high: Double
}

struct BlockSpan: Equatable {
    let start: Double
    let end: Double
}

struct ZoneShare: Equatable {
    let zone: Int
    let share: Double
    let seconds: Double
}

struct TrainingEffectData: Equatable {
    let label: String?
    let aerobic: Double?
    let anaerobic: Double?
    let highZoneSeconds: Double?
    let load: Double?
}

struct AnalysisItem: Identifiable, Equatable, Codable {
    let id: Int
    let text: String
    let evidence: String?
    let why: String
    let blockOrdinal: Int?
}

enum AnalysisTag: Equatable {
    case fix, good, expected
}

struct AnalysisEntry: Identifiable, Equatable {
    let id: Int
    let tag: AnalysisTag
    let title: String
    let evidence: String?
    let why: String
}

struct WorkoutAnalysisSummary: Equatable {
    let feedback: [String]
    let next: String?
    let entries: [AnalysisEntry]

    var coachFacts: [String] {
        feedback + entries.map { entry in [entry.title, entry.evidence, entry.why].compactMap { $0 }.joined(separator: ". ") } + [next].compactMap { $0 }
    }
}

struct AnalysisColumns: Equatable, Codable {
    let negative: [AnalysisItem]
    let positive: [AnalysisItem]
    let expected: [AnalysisItem]
}

struct WorkoutReading: Equatable {
    let findings: [String]
    let evolution: String?
    let findingsOnDevice: Bool
    let evolutionOnDevice: Bool
}

struct ScoreRowData: Identifiable, Equatable {
    let part: ScorePart
    let name: String
    let points: Double
    let maximum: Double
    let pointsText: String?
    let reasonText: String?

    var id: ScorePart { part }
    var isIncluded: Bool { maximum > 0 }
}

struct WorkoutAnalysisInputs {
    let watchZones: HeartRateZones?
    let thresholdByDay: [Day: Int]
    let dailyLoad: [Day: Double]
    let readinessByDay: [String: Int]
    var dailyByDay: [String: DailyRecord] = [:]
    var legDays: Set<Day> = []
    var hotSessions: [Int64: Int] = [:]
    var races = RaceIndex()
    var includedHeatByActivity: [Int64: Double] = [:]
    var maxHeartRate: Int?
    var coursedByActivity: [Int64: CoursedRun] = [:]
}

struct ZoneBar: Equatable, Sendable {
    let floors: [Int]
    let seconds: [Double]
}

struct ZoneRulerData: Equatable, Sendable {
    let watch: ZoneBar
    let threshold: ZoneBar?
    let divergence: Int?
    let thresholdHeartRate: Int?
}

struct ZoneSegment: Equatable {
    let zone: Int
    let start: Double
    let end: Double
}

struct ZoneMark: Equatable, Identifiable {
    let id: Int
    let bpm: Int
    let position: Double
}

struct KilometerWind: Equatable {
    let headwind: Bool
    let speedText: String
    let calmPace: String
}

struct KilometerElevation: Equatable {
    let climb: Int
    let descent: Int
    let flatPace: String
}

struct SavedCourseMatchKey: Equatable {
    let activityId: Int64
    let trackPoints: Int
    let library: CourseLibrary
}
