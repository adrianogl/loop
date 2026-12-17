import Foundation
import LoopCore

public struct PhaseChallengeWeek: Codable, Sendable, Equatable, Identifiable {
    public let key: String
    public let weekStart: Day
    public let weekIndex: Int?
    public let phase: TrainerPhase
    public let kind: PhaseChallengeKind
    public let heartRateCeiling: Int?
    public let evidence: PhaseChallengeEvidence
    public let ticks: [PhaseChallengeTick]
    public let isClosed: Bool
    public let recordedAt: Date

    public init(
        key: String, weekStart: Day, weekIndex: Int?, phase: TrainerPhase, kind: PhaseChallengeKind, heartRateCeiling: Int?,
        evidence: PhaseChallengeEvidence, ticks: [PhaseChallengeTick], isClosed: Bool, recordedAt: Date
    ) {
        self.key = key
        self.weekStart = weekStart
        self.weekIndex = weekIndex
        self.phase = phase
        self.kind = kind
        self.heartRateCeiling = heartRateCeiling
        self.evidence = evidence
        self.ticks = ticks
        self.isClosed = isClosed
        self.recordedAt = recordedAt
    }

    public var id: Day { weekStart }
    public var doneCount: Int { ticks.filter { $0.state == .done }.count }
    public var isDone: Bool { !ticks.isEmpty && doneCount == ticks.count }

    public var challenge: PhaseChallenge {
        PhaseChallenge(
            key: key, kind: kind, phase: phase, heartRateCeiling: heartRateCeiling, evidence: evidence, weekStart: weekStart, ticks: ticks, daysLeft: 0
        )
    }
}

public struct PhaseChallengeTally: Sendable, Equatable {
    public let done: Int
    public let missed: Int
    public let streak: Int

    public init(done: Int, missed: Int, streak: Int) {
        self.done = done
        self.missed = missed
        self.streak = streak
    }
}
