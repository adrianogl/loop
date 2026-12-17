import Foundation
import LoopCore

public enum PhaseChallengeKind: String, Codable, Sendable, CaseIterable {
    case easyHeartRate
    case qualityOnTarget
    case longComplete
}

public enum PhaseChallengeTickState: String, Codable, Sendable, Equatable {
    case done
    case failed
    case pending
}

public struct PhaseChallengeTick: Codable, Sendable, Equatable, Identifiable {
    public let day: Day
    public let state: PhaseChallengeTickState
    public let heartRate: Int?
    public let activityId: Int64?

    public init(day: Day, state: PhaseChallengeTickState, heartRate: Int?, activityId: Int64?) {
        self.day = day
        self.state = state
        self.heartRate = heartRate
        self.activityId = activityId
    }

    public var id: Day { day }
}

public struct PhaseChallengeEvidence: Codable, Sendable, Equatable {
    public let flagged: Int
    public let total: Int

    public init(flagged: Int, total: Int) {
        self.flagged = flagged
        self.total = total
    }
}

public struct PhaseChallenge: Sendable, Equatable {
    public let key: String
    public let kind: PhaseChallengeKind
    public let phase: TrainerPhase
    public let heartRateCeiling: Int?
    public let evidence: PhaseChallengeEvidence
    public let weekStart: Day
    public let ticks: [PhaseChallengeTick]
    public let daysLeft: Int

    public init(
        key: String, kind: PhaseChallengeKind, phase: TrainerPhase, heartRateCeiling: Int?, evidence: PhaseChallengeEvidence,
        weekStart: Day, ticks: [PhaseChallengeTick], daysLeft: Int
    ) {
        self.key = key
        self.kind = kind
        self.phase = phase
        self.heartRateCeiling = heartRateCeiling
        self.evidence = evidence
        self.weekStart = weekStart
        self.ticks = ticks
        self.daysLeft = daysLeft
    }
}

public struct PhaseChallengeState: Sendable, Equatable {
    public let current: PhaseChallenge?
    public let completed: Set<String>
}
