import Foundation
import LoopCore

public struct HistoryBadgeActivity: Sendable, Equatable {
    public let id: Int64
    public let start: Date
    public let day: Day
    public let isRun: Bool
    public let meters: Double
    public let ascent: Double
    public let seconds: Double

    public init(id: Int64, start: Date, day: Day, isRun: Bool, meters: Double = 0, ascent: Double = 0, seconds: Double = 0) {
        self.id = id
        self.start = start
        self.day = day
        self.isRun = isRun
        self.meters = meters
        self.ascent = ascent
        self.seconds = seconds
    }
}

public struct HistoryBadgeTotals: Sendable, Equatable {
    public let kilometers: Int
    public let runs: Int
    public let longRuns: Int
    public let ascent: Int
    public let strength: Int
    public let weeks: Int
    public let weeksRecord: Int

    public init(kilometers: Int, runs: Int, longRuns: Int, ascent: Int, strength: Int, weeks: Int, weeksRecord: Int) {
        self.kilometers = kilometers
        self.runs = runs
        self.longRuns = longRuns
        self.ascent = ascent
        self.strength = strength
        self.weeks = weeks
        self.weeksRecord = weeksRecord
    }
}

public struct HistoryBadgeBoard: Sendable, Equatable {
    public static let kinds: [PlanBadgeKind] = [.totalDistance, .runCount, .longRun, .totalAscent, .strengthCount, .runWeeks]

    public let board: PlanBadgeBoard
    public let totals: HistoryBadgeTotals

    public init(board: PlanBadgeBoard, totals: HistoryBadgeTotals) {
        self.board = board
        self.totals = totals
    }

    public func badges(_ kind: PlanBadgeKind) -> [PlanBadge] {
        board.badges.filter { $0.kind == kind }
    }
}
