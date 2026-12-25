import Foundation
import LoopCore

public enum TrainerFocus: String, Codable, Sendable, CaseIterable {
    case performance
    case volume
    case maintenance
    case comeback

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = TrainerFocus(rawValue: value) ?? .performance
    }
}

public struct TrainerCycleSettings: Codable, Sendable, Equatable {
    public var focus: TrainerFocus
    public var referenceMeters: Double?
    public var weeks: Int
    public var continuous: Bool
    public var increaseMeters: Double
    public var maximumPeakMeters: Double

    public init(
        focus: TrainerFocus, referenceMeters: Double? = nil, weeks: Int, continuous: Bool, increaseMeters: Double, maximumPeakMeters: Double
    ) {
        self.focus = focus
        self.referenceMeters = referenceMeters
        self.weeks = weeks
        self.continuous = continuous
        self.increaseMeters = increaseMeters
        self.maximumPeakMeters = maximumPeakMeters
    }
}

public struct TrainerWeekCycle: Codable, Sendable, Equatable {
    public var focus: TrainerFocus
    public var weeks: Int
    public var referenceMeters: Double?

    public init(focus: TrainerFocus, weeks: Int, referenceMeters: Double? = nil) {
        self.focus = focus
        self.weeks = weeks
        self.referenceMeters = referenceMeters
    }

    init(_ settings: TrainerCycleSettings) {
        self.init(focus: settings.focus, weeks: settings.weeks, referenceMeters: settings.referenceMeters)
    }
}

public struct TrainerCycleRecord: Codable, Sendable, Equatable, Identifiable {
    public var number: Int
    public var focus: TrainerFocus
    public var first: Day
    public var last: Day
    public var startMeters: Double
    public var peakMeters: Double
    public var doneShare: Double
    public var verdict: TrainerCycleVerdict
    public var reason: String

    public var id: Int { number }

    public init(
        number: Int, focus: TrainerFocus, first: Day, last: Day, startMeters: Double, peakMeters: Double, doneShare: Double,
        verdict: TrainerCycleVerdict, reason: String
    ) {
        self.number = number
        self.focus = focus
        self.first = first
        self.last = last
        self.startMeters = startMeters
        self.peakMeters = peakMeters
        self.doneShare = doneShare
        self.verdict = verdict
        self.reason = reason
    }
}

public struct TrainerNextPlan: Codable, Sendable, Equatable {
    public var start: Day
    public var target: TrainerTarget
    public var structure: [Int: TrainerDayKind]
    public var dayPreference: TrainerDayPreference
    public var startMeters: Double
    public var peakMeters: Double
    public var lightWeeks: [Day]
    public var longMode: TrainerLongMode
    public var paceOverrides: [TrainerPaceKind: Double]
    public var hills: Bool

    public init(
        start: Day, target: TrainerTarget, structure: [Int: TrainerDayKind], dayPreference: TrainerDayPreference, startMeters: Double,
        peakMeters: Double, lightWeeks: [Day] = [], longMode: TrainerLongMode = .continuous, paceOverrides: [TrainerPaceKind: Double] = [:],
        hills: Bool = true
    ) {
        self.start = start
        self.target = target
        self.structure = structure
        self.dayPreference = dayPreference
        self.startMeters = startMeters
        self.peakMeters = peakMeters
        self.lightWeeks = lightWeeks
        self.longMode = longMode
        self.paceOverrides = paceOverrides
        self.hills = hills
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            start: try container.decode(Day.self, forKey: .start),
            target: try container.decode(TrainerTarget.self, forKey: .target),
            structure: try container.decode([Int: TrainerDayKind].self, forKey: .structure),
            dayPreference: try container.decode(TrainerDayPreference.self, forKey: .dayPreference),
            startMeters: try container.decode(Double.self, forKey: .startMeters),
            peakMeters: try container.decode(Double.self, forKey: .peakMeters),
            lightWeeks: try container.decode([Day].self, forKey: .lightWeeks),
            longMode: try container.decode(TrainerLongMode.self, forKey: .longMode),
            paceOverrides: try container.decode([TrainerPaceKind: Double].self, forKey: .paceOverrides),
            hills: try container.decodeIfPresent(Bool.self, forKey: .hills) ?? true
        )
    }

    public var firstWeek: Day { start.isoWeekStart == start ? start : start.isoWeekStart.adding(days: TrainerEngineConstants.daysPerWeek) }
}

public struct TrainerCycleWeekSummary: Sendable, Equatable, Identifiable {
    public var week: TrainerWeek
    public var sessions: [String]
    public var finishMeters: Double?
    public var hillRun: String?

    public var id: Int { week.index }
}

public enum TrainerCycleState: Sendable, Equatable {
    case done(TrainerCycleRecord)
    case current(week: Int)
    case forecast
}

public struct TrainerCycleOutlook: Sendable, Equatable, Identifiable {
    public var number: Int
    public var focus: TrainerFocus
    public var first: Day
    public var last: Day
    public var startMeters: Double
    public var peakMeters: Double
    public var weekMeters: [Double]
    public var state: TrainerCycleState
    public var holdsPeak: Bool

    public var id: Int { number }
}
