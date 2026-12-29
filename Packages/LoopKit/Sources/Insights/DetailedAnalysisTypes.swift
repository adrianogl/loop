import Foundation
import LoopCore
import WorkoutAnalysis

public enum DetailedFindingKind: String, Sendable, Equatable, CaseIterable {
    case completion, fadeKm, hrDrift, startPace, readiness, weekLoad, hrAtPace, pauses, repsConsistency, goal
}

public enum DetailedTone: Sendable, Equatable {
    case fix, good, info
}

public struct DetailedEvidence: Sendable, Equatable {
    public var key: String
    public var value: Double

    public init(key: String, value: Double) {
        self.key = key
        self.value = value
    }
}

public struct DetailedBar: Sendable, Equatable {
    public var label: String
    public var value: String
    public var share: Double
    public var isCurrent: Bool
}

public struct DetailedFinding: Sendable, Equatable, Identifiable {
    public var kind: DetailedFindingKind
    public var tone: DetailedTone
    public var title: String
    public var text: String
    public var bars: [DetailedBar]
    public var evidence: [DetailedEvidence]

    public var id: DetailedFindingKind { kind }

    public init(kind: DetailedFindingKind, tone: DetailedTone, title: String, text: String, bars: [DetailedBar] = [], evidence: [DetailedEvidence]) {
        self.kind = kind
        self.tone = tone
        self.title = title
        self.text = text
        self.bars = bars
        self.evidence = evidence
    }

    public func value(_ key: String) -> Double? {
        evidence.first { $0.key == key }?.value
    }
}

public struct DetailedSplit: Sendable, Equatable, Identifiable {
    public var km: Int
    public var paceSeconds: Double
    public var heartRate: Double?
    public var climb: Double
    public var descent: Double
    public var meters = DetailedAnalysisConstants.metersPerKilometer
    var startSeconds = 0.0
    var endSeconds = 0.0

    public var id: Int { km }

    public var levelPace: Double {
        flatPace(paceSeconds, distance: meters, climb: climb, descent: descent)
    }

    public init(km: Int, paceSeconds: Double, heartRate: Double?, climb: Double = 0, descent: Double = 0) {
        self.km = km
        self.paceSeconds = paceSeconds
        self.heartRate = heartRate
        self.climb = climb
        self.descent = descent
    }
}

public struct DetailedRunPoint: Sendable, Equatable, Identifiable {
    public var activityId: Int64
    public var day: Day
    public var pace: Double?
    public var heartRate: Double?
    public var kilometers: Double
    public var isOutlier = false
    public var totalKilometers: Double?

    public var id: Int64 { activityId }
    public var hasStrides: Bool { totalKilometers != nil }

    public func value(_ kind: DetailedMetricKind) -> Double? {
        switch kind {
        case .pace: pace
        case .heartRate: heartRate
        case .distance: kilometers > 0 ? kilometers : nil
        }
    }
}

public struct DetailedKPIs: Sendable, Equatable {
    public var driftPercent: Double?
    public var driftAverage: Double?
}

public enum DetailedRecommendationKind: String, Sendable, Equatable {
    case startPace, fuel, swapDay, easeWeek
}

public struct DetailedRecommendation: Sendable, Equatable, Identifiable {
    public var kind: DetailedRecommendationKind
    public var title: String
    public var reason: String
    public var number: Double

    public var id: DetailedRecommendationKind { kind }

    public init(kind: DetailedRecommendationKind, title: String, reason: String, number: Double) {
        self.kind = kind
        self.title = title
        self.reason = reason
        self.number = number
    }
}

public struct DetailedGoalNote: Sendable, Equatable {
    public var title: String
    public var status: String?
    public var isMet: Bool
    public var lines: [String]

    public init(title: String, status: String?, isMet: Bool, lines: [String]) {
        self.title = title
        self.status = status
        self.isMet = isMet
        self.lines = lines
    }
}

public struct DetailedKindRun: Sendable, Equatable {
    public var activityId: Int64
    public var kilometers: Double
    public var day: Day
    public var hasStrides = false
}

public enum DetailedWeekLevel: Sendable, Equatable, CaseIterable {
    case heavy, warm, slightlyWarm, even, slightlyCool, cool
}

public struct DetailedWeekLoad: Sendable, Equatable {
    public var lastKilometers: Double
    public var averageKilometers: Double
    public var percent: Double
    public var hadIntervals: Bool
    public var days: Int
    public var averageWeeks: Int
    public var activityIds: [Int64]

    public var level: DetailedWeekLevel {
        switch percent.rounded() {
        case DetailedAnalysisConstants.heavyWeekPercent...: .heavy
        case DetailedAnalysisConstants.warmWeekPercent...: .warm
        case DetailedAnalysisConstants.evenWeekPercent...: .slightlyWarm
        case (-DetailedAnalysisConstants.evenWeekPercent).nextUp...: .even
        case (-DetailedAnalysisConstants.warmWeekPercent).nextUp...: .slightlyCool
        default: .cool
        }
    }
}

public struct DetailedAnalysis: Sendable, Equatable {
    public var kind: RunKind
    public var kpis: DetailedKPIs
    public var splits: [DetailedSplit]
    public var fadeKm: Int?
    public var pauseKilometers: [Double]
    public var current: DetailedRunPoint
    public var similar: [DetailedRunPoint]
    public var comparison: DetailedComparison?
    public var plannedMeters: Double?
    public var windowDays: Int
    public var readinessDays: Int
    public var findings: [DetailedFinding]
    public var recommendations: [DetailedRecommendation]
    public var work: BlockWork? = nil
    public var blockFindings: [Finding] = []
    public var pauseSeconds: [Double] = []
    public var sameKind: [DetailedKindRun] = []
    public var weekLoad: DetailedWeekLoad? = nil
    public var recoveryDrops: [Int: Double] = [:]
    public var partialSplit: DetailedSplit? = nil
    public var strides: DetailedStrides? = nil

    public var compared: [DetailedRunPoint] { similar.filter { !$0.isOutlier } }

    public func finding(_ kind: DetailedFindingKind) -> DetailedFinding? {
        findings.first { $0.kind == kind }
    }
}
