import Foundation
import LoopCore

public struct PlanRunAnalysis: Codable, Sendable, Equatable {
    public let activityId: Int64
    public let day: Day
    public let fadeKm: Int?
    public let pauses: Int?
    public let firstPauseKm: Int?
    public let activeOnTarget: Int?
    public let activeTotal: Int?
    public let activeOnTargetMeters: Double?
    public let activeMeters: Double?
    public let analyzedAt: Date?
    public let version: Int?

    public init(run: TrainerRun, analyzedAt: Date? = nil) {
        activityId = run.activityId
        day = run.day
        fadeKm = run.fadeKm
        pauses = run.pauses
        firstPauseKm = run.firstPauseKm
        activeOnTarget = run.activeOnTarget
        activeTotal = run.activeTotal
        activeOnTargetMeters = run.activeOnTargetMeters
        activeMeters = run.activeMeters
        self.analyzedAt = analyzedAt
        version = PlanRunAnalysisConstants.analysisVersion
    }
}

public struct PlanHeartRateCeiling: Sendable, Equatable {
    public let bpm: Int
    public let seenAt: Date

    public init(bpm: Int, seenAt: Date) {
        self.bpm = bpm
        self.seenAt = seenAt
    }
}
