import Foundation
import LoopCore

public enum PlanWeekGap: Sendable, Equatable {
    case long
    case quality(Int)
    case strength(Int)
    case kilometers(Double)
}

public struct PlanWeekScore: Sendable, Equatable {
    public let value: Int
    public let execution: Int?
    public let volumePercent: Int?
    public let strengthDone: Int
    public let strengthPlanned: Int
    public let sleepSeconds: Double?
    public let sleepScore: Int?

    public init(value: Int, execution: Int?, volumePercent: Int?, strengthDone: Int, strengthPlanned: Int, sleepSeconds: Double?, sleepScore: Int?) {
        self.value = value
        self.execution = execution
        self.volumePercent = volumePercent
        self.strengthDone = strengthDone
        self.strengthPlanned = strengthPlanned
        self.sleepSeconds = sleepSeconds
        self.sleepScore = sleepScore
    }
}

public struct PlanWeekResult: Sendable, Equatable {
    public let index: Int
    public let start: Day
    public let phase: TrainerPhase
    public let isLight: Bool
    public let isClosed: Bool
    public let plannedMeters: Double
    public let doneMeters: Double
    public let strongOnTarget: Int
    public let strongMissed: Int
    public let strongPending: Int
    public let longClosed: Bool?
    public let strengthDone: Int
    public let strengthPlanned: Int
    public let counts: Bool
    public let canStillCount: Bool
    public let gaps: [PlanWeekGap]
    public let score: PlanWeekScore?

    public init(
        index: Int, start: Day, phase: TrainerPhase, isLight: Bool, isClosed: Bool, plannedMeters: Double, doneMeters: Double,
        strongOnTarget: Int, strongMissed: Int, strongPending: Int, longClosed: Bool?, strengthDone: Int, strengthPlanned: Int,
        counts: Bool, canStillCount: Bool, gaps: [PlanWeekGap], score: PlanWeekScore?
    ) {
        self.index = index
        self.start = start
        self.phase = phase
        self.isLight = isLight
        self.isClosed = isClosed
        self.plannedMeters = plannedMeters
        self.doneMeters = doneMeters
        self.strongOnTarget = strongOnTarget
        self.strongMissed = strongMissed
        self.strongPending = strongPending
        self.longClosed = longClosed
        self.strengthDone = strengthDone
        self.strengthPlanned = strengthPlanned
        self.counts = counts
        self.canStillCount = canStillCount
        self.gaps = gaps
        self.score = score
    }
}

public struct PlanStreakWeek: Codable, Sendable, Equatable {
    public let start: Day
    public let counted: Bool
    public let score: Int?

    public init(start: Day, counted: Bool, score: Int?) {
        self.start = start
        self.counted = counted
        self.score = score
    }
}

public struct PlanStreakSummary: Sendable, Equatable {
    public let current: Int
    public let record: Int

    public init(current: Int, record: Int) {
        self.current = current
        self.record = record
    }
}

public struct PlanScoreBar: Sendable, Equatable, Identifiable {
    public let start: Day
    public let value: Int
    public let isShown: Bool
    public let isAboveExpected: Bool

    public init(start: Day, value: Int, isShown: Bool, isAboveExpected: Bool) {
        self.start = start
        self.value = value
        self.isShown = isShown
        self.isAboveExpected = isAboveExpected
    }

    public var id: Day { start }
}

public struct PlanStrengthSchedule: Sendable, Equatable {
    public static let none = PlanStrengthSchedule(mfit: [], plan: nil)

    public let mfit: [TrainerStrengthSession]
    public let plan: StrengthPlan?
    public let pauses: MFITPauses

    public init(mfit: [TrainerStrengthSession], plan: StrengthPlan?, pauses: MFITPauses = .none) {
        self.mfit = mfit
        self.plan = plan
        self.pauses = pauses
    }
}
