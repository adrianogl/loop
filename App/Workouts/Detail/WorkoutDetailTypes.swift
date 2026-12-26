import Storage
import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

struct WorkoutSummary: Equatable {
    let title: String
    let dateText: String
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
    var place: String? = nil
    var timeText: String? = nil
    var kind: String? = nil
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
    var isHeartRateComparable = true

    var id: Int64 { activityId }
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
    let why: String?
    var kind: FindingKind? = nil
    var positions: [Int] = []
}

struct AnalysisNext: Equatable {
    let title: String
    let text: String
}

struct WorkoutAnalysisSummary: Equatable {
    let headline: String?
    let sentences: [String]
    let next: AnalysisNext?
    let entries: [AnalysisEntry]

    var paragraph: String? {
        sentences.isEmpty ? nil : sentences.joined(separator: " ")
    }

    var opening: String? {
        headline.map { [$0 + ".", sentences.first].compactMap { $0 }.joined(separator: " ") }
    }

    var coachFacts: [String] {
        [headline.map { $0 + "." }, paragraph].compactMap { $0 }
            + entries.map { entry in [entry.title, entry.evidence, entry.why].compactMap { $0 }.joined(separator: ". ") }
            + [next.map { "\($0.title): \($0.text)" }].compactMap { $0 }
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
    var races = RaceIndex()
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

struct WorkoutActionsKey: Hashable {
    let activityId: Int64
    let canShare: Bool
    let isConnected: Bool
    let isSent: Bool
    let isSending: Bool
}
